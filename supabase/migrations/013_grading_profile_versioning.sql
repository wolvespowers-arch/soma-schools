
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 013: GRADING PROFILE VERSIONING
-- ============================================

-- ============================================
-- 1. PROTECT HISTORICAL GRADING PROFILES
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_historical_grading_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF EXISTS (
      SELECT 1
      FROM public.report_cards rc
      WHERE rc.school_id = OLD.school_id
        AND rc.grading_profile_id = OLD.id
    ) THEN
      RAISE EXCEPTION
        'This grading profile is linked to reports and cannot be deleted.';
    END IF;

    RETURN OLD;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.report_cards rc
    WHERE rc.school_id = OLD.school_id
      AND rc.grading_profile_id = OLD.id
  ) THEN
    IF NEW.name IS DISTINCT FROM OLD.name
       OR NEW.academic_level IS DISTINCT FROM OLD.academic_level
       OR NEW.assessment_model IS DISTINCT FROM OLD.assessment_model
       OR NEW.max_score IS DISTINCT FROM OLD.max_score
       OR NEW.version IS DISTINCT FROM OLD.version
       OR NEW.description IS DISTINCT FROM OLD.description
    THEN
      RAISE EXCEPTION
        'This grading profile is used by reports. Create a new version instead.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_historical_grading_profiles
ON public.grading_profiles;

CREATE TRIGGER protect_historical_grading_profiles
BEFORE UPDATE OR DELETE
ON public.grading_profiles
FOR EACH ROW
EXECUTE FUNCTION public.prevent_historical_grading_changes();


-- ============================================
-- 2. PROTECT HISTORICAL GRADE BANDS
-- AND GRADING DIVISIONS
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_historical_grading_child_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_profile_id UUID;
  v_school_id UUID;
BEGIN
  v_profile_id := OLD.grading_profile_id;
  v_school_id := OLD.school_id;

  IF EXISTS (
    SELECT 1
    FROM public.report_cards rc
    WHERE rc.school_id = v_school_id
      AND rc.grading_profile_id = v_profile_id
  ) THEN
    RAISE EXCEPTION
      'These grading settings belong to a profile used by reports. Create a new grading profile version instead.';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_historical_grade_bands
ON public.grade_bands;

CREATE TRIGGER protect_historical_grade_bands
BEFORE UPDATE OR DELETE
ON public.grade_bands
FOR EACH ROW
EXECUTE FUNCTION public.prevent_historical_grading_child_changes();

DROP TRIGGER IF EXISTS protect_historical_grading_divisions
ON public.grading_divisions;

CREATE TRIGGER protect_historical_grading_divisions
BEFORE UPDATE OR DELETE
ON public.grading_divisions
FOR EACH ROW
EXECUTE FUNCTION public.prevent_historical_grading_child_changes();


-- ============================================
-- 3. PROTECT GRADING PROFILE IDENTITY
-- ============================================

CREATE OR REPLACE FUNCTION public.protect_grading_profile_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.school_id IS DISTINCT FROM OLD.school_id
     OR NEW.version IS DISTINCT FROM OLD.version
     OR NEW.name IS DISTINCT FROM OLD.name
  THEN
    RAISE EXCEPTION
      'Grading profile identity cannot be changed. Create a new version instead.';
  END IF;

  IF OLD.status = 'archived'
     AND NEW.status <> OLD.status
  THEN
    RAISE EXCEPTION
      'An archived grading profile cannot be reactivated.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_grading_profile_identity
ON public.grading_profiles;

CREATE TRIGGER protect_grading_profile_identity
BEFORE UPDATE
ON public.grading_profiles
FOR EACH ROW
EXECUTE FUNCTION public.protect_grading_profile_identity();


-- ============================================
-- 4. ONE ACTIVE DEFAULT PROFILE PER SCHOOL
-- ============================================

CREATE UNIQUE INDEX IF NOT EXISTS
  grading_profiles_one_active_default_per_school
ON public.grading_profiles (school_id)
WHERE is_default = TRUE
  AND status = 'active';


-- ============================================
-- 5. CREATE A NEW GRADING PROFILE VERSION
-- ============================================

CREATE OR REPLACE FUNCTION public.create_grading_profile_version(
  p_school_id UUID,
  p_source_profile_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_source public.grading_profiles%ROWTYPE;
  v_new_profile_id UUID;
  v_new_version INTEGER;
  v_actor UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION
      'You are not authorized to manage grading profiles';
  END IF;

  SELECT *
  INTO v_source
  FROM public.grading_profiles
  WHERE id = p_source_profile_id
    AND school_id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Source grading profile not found';
  END IF;

  IF v_source.status <> 'active' THEN
    RAISE EXCEPTION
      'Only active grading profiles can be versioned';
  END IF;

  -- Serialize version creation for the same school/profile name.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(
      p_school_id::TEXT || ':' || v_source.name,
      0
    )
  );

  SELECT COALESCE(MAX(version), 0) + 1
  INTO v_new_version
  FROM public.grading_profiles
  WHERE school_id = p_school_id
    AND name = v_source.name;

  -- Create the new version without making it default yet.
  INSERT INTO public.grading_profiles (
    school_id,
    name,
    academic_level,
    assessment_model,
    max_score,
    version,
    is_default,
    status,
    description
  )
  VALUES (
    v_source.school_id,
    v_source.name,
    v_source.academic_level,
    v_source.assessment_model,
    v_source.max_score,
    v_new_version,
    FALSE,
    'active',
    v_source.description
  )
  RETURNING id INTO v_new_profile_id;

  -- Copy grade bands.
  INSERT INTO public.grade_bands (
    school_id,
    grading_profile_id,
    grade_label,
    min_score,
    max_score,
    points,
    aggregate_points,
    comment_label,
    sort_order
  )
  SELECT
    school_id,
    v_new_profile_id,
    grade_label,
    min_score,
    max_score,
    points,
    aggregate_points,
    comment_label,
    sort_order
  FROM public.grade_bands
  WHERE school_id = p_school_id
    AND grading_profile_id = p_source_profile_id;

  -- Copy grading divisions.
  INSERT INTO public.grading_divisions (
    school_id,
    grading_profile_id,
    division_label,
    min_aggregate,
    max_aggregate,
    sort_order,
    description
  )
  SELECT
    school_id,
    v_new_profile_id,
    division_label,
    min_aggregate,
    max_aggregate,
    sort_order,
    description
  FROM public.grading_divisions
  WHERE school_id = p_school_id
    AND grading_profile_id = p_source_profile_id;

  -- Archive the previous version.
  UPDATE public.grading_profiles
  SET status = 'archived',
      is_default = FALSE
  WHERE id = p_source_profile_id
    AND school_id = p_school_id;

  -- Transfer the default setting only after archiving
  -- the previous default version.
  IF v_source.is_default THEN
    UPDATE public.grading_profiles
    SET is_default = TRUE
    WHERE id = v_new_profile_id
      AND school_id = p_school_id;
  END IF;

  RETURN v_new_profile_id;
END;
$$;


-- ============================================
-- 6. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.create_grading_profile_version(UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.create_grading_profile_version(UUID, UUID)
TO authenticated;

REVOKE ALL ON FUNCTION
public.prevent_historical_grading_changes()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.prevent_historical_grading_child_changes()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.protect_grading_profile_identity()
FROM PUBLIC, anon, authenticated;


-- ============================================
-- END OF MIGRATION 013
-- ============================================
