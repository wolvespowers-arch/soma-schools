
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 017
-- ASSESSMENT CREATION AND SUBJECT SELECTION
-- ============================================

BEGIN;

-- ============================================
-- 1. OPTIONAL ASSESSMENT STREAM
-- ============================================

ALTER TABLE public.assessments
ADD COLUMN IF NOT EXISTS stream_id UUID;

-- Ensure the selected stream belongs to the
-- assessment's class and school.

ALTER TABLE public.assessments
ADD CONSTRAINT assessments_stream_class_school_fkey
FOREIGN KEY (stream_id, class_id, school_id)
REFERENCES public.streams(id, class_id, school_id)
ON DELETE RESTRICT;


CREATE INDEX IF NOT EXISTS idx_assessments_stream
ON public.assessments(school_id, stream_id);


-- ============================================
-- 2. VALIDATE ASSESSMENT CONFIGURATION
-- ============================================

CREATE OR REPLACE FUNCTION
public.validate_assessment_configuration()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_class_year UUID;
  v_term_year UUID;
  v_class_status TEXT;
  v_term_status TEXT;
  v_stream_status TEXT;
BEGIN

  SELECT c.academic_year_id, c.status
  INTO v_class_year, v_class_status
  FROM public.classes c
  WHERE c.id = NEW.class_id
    AND c.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'The selected class does not belong to this school.';
  END IF;

  IF v_class_status <> 'active' THEN
    RAISE EXCEPTION
      'Assessments cannot be created for inactive classes.';
  END IF;

  IF v_class_year <> NEW.academic_year_id THEN
    RAISE EXCEPTION
      'The selected class does not belong to the selected academic year.';
  END IF;


  SELECT t.academic_year_id, t.status
  INTO v_term_year, v_term_status
  FROM public.academic_terms t
  WHERE t.id = NEW.term_id
    AND t.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'The selected term does not belong to this school.';
  END IF;

  IF v_term_year <> NEW.academic_year_id THEN
    RAISE EXCEPTION
      'The selected term does not belong to the selected academic year.';
  END IF;

  IF v_term_status = 'completed' THEN
    RAISE EXCEPTION
      'Cannot create a new assessment in a completed term.';
  END IF;


  IF NEW.stream_id IS NOT NULL THEN

    SELECT s.status
    INTO v_stream_status
    FROM public.streams s
    WHERE s.id = NEW.stream_id
      AND s.class_id = NEW.class_id
      AND s.school_id = NEW.school_id;

    IF NOT FOUND OR v_stream_status <> 'active' THEN
      RAISE EXCEPTION
        'The selected stream is invalid or inactive.';
    END IF;

  END IF;

  RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS validate_assessment_configuration
ON public.assessments;

CREATE TRIGGER validate_assessment_configuration
BEFORE INSERT OR UPDATE
ON public.assessments
FOR EACH ROW
EXECUTE FUNCTION
public.validate_assessment_configuration();


-- ============================================
-- 3. PROTECT PUBLISHED ASSESSMENTS
-- ============================================

CREATE OR REPLACE FUNCTION
public.protect_published_assessment()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN

  IF TG_OP = 'DELETE' THEN
    IF OLD.status <> 'draft' THEN
      RAISE EXCEPTION
        'Published or archived assessments cannot be deleted.';
    END IF;

    RAISE EXCEPTION
      'Assessments cannot be permanently deleted.';
  END IF;


  IF OLD.status <> 'draft' THEN

    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.school_id IS DISTINCT FROM OLD.school_id
       OR NEW.academic_year_id IS DISTINCT FROM OLD.academic_year_id
       OR NEW.term_id IS DISTINCT FROM OLD.term_id
       OR NEW.class_id IS DISTINCT FROM OLD.class_id
       OR NEW.stream_id IS DISTINCT FROM OLD.stream_id
       OR NEW.title IS DISTINCT FROM OLD.title
       OR NEW.assessment_type IS DISTINCT FROM OLD.assessment_type
       OR NEW.assessment_date IS DISTINCT FROM OLD.assessment_date
       OR NEW.description IS DISTINCT FROM OLD.description
       OR NEW.created_by IS DISTINCT FROM OLD.created_by THEN

      RAISE EXCEPTION
        'Published or archived assessment details cannot be changed.';
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status
       AND NOT (
         OLD.status = 'published'
         AND NEW.status = 'archived'
       ) THEN

      RAISE EXCEPTION
        'This assessment status transition is not allowed.';
    END IF;

  END IF;

  RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS protect_published_assessment
ON public.assessments;

CREATE TRIGGER protect_published_assessment
BEFORE UPDATE OR DELETE
ON public.assessments
FOR EACH ROW
EXECUTE FUNCTION
public.protect_published_assessment();


-- ============================================
-- 4. PROTECT ASSESSMENT SUBJECTS
-- ============================================

CREATE OR REPLACE FUNCTION
public.protect_published_assessment_subject()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_assessment_id UUID;
  v_school_id UUID;
  v_status TEXT;
BEGIN

  IF TG_OP = 'DELETE' THEN
    v_assessment_id := OLD.assessment_id;
    v_school_id := OLD.school_id;
  ELSE
    v_assessment_id := NEW.assessment_id;
    v_school_id := NEW.school_id;
  END IF;

  SELECT a.status
  INTO v_status
  FROM public.assessments a
  WHERE a.id = v_assessment_id
    AND a.school_id = v_school_id;

  IF v_status IS DISTINCT FROM 'draft' THEN
    RAISE EXCEPTION
      'Subjects in published or archived assessments cannot be changed or deleted.';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION
      'Assessment subjects cannot be permanently deleted.';
  END IF;

  RETURN NEW;

END;
$$;


DROP TRIGGER IF EXISTS protect_published_assessment_subject
ON public.assessment_subjects;

CREATE TRIGGER protect_published_assessment_subject
BEFORE UPDATE OR DELETE
ON public.assessment_subjects
FOR EACH ROW
EXECUTE FUNCTION
public.protect_published_assessment_subject();


-- ============================================
-- 5. CREATE ASSESSMENT
-- ============================================

CREATE OR REPLACE FUNCTION
public.create_school_assessment(
  p_school_id UUID,
  p_academic_year_id UUID,
  p_term_id UUID,
  p_class_id UUID,
  p_title TEXT,
  p_assessment_type TEXT,
  p_assessment_date DATE DEFAULT NULL,
  p_description TEXT DEFAULT NULL,
  p_stream_id UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_assessment_id UUID;
  v_teacher_authorized BOOLEAN;
BEGIN

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships m
    WHERE m.school_id = p_school_id
      AND m.user_id = v_actor
      AND m.status = 'active'
  ) THEN
    RAISE EXCEPTION
      'You are not an active member of this school.';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN

    SELECT EXISTS (
      SELECT 1
      FROM public.teachers t
      JOIN public.teaching_assignments ta
        ON ta.teacher_id = t.id
       AND ta.school_id = t.school_id
      JOIN public.class_subjects cs
        ON cs.id = ta.class_subject_id
       AND cs.school_id = ta.school_id
      WHERE t.school_id = p_school_id
        AND t.user_id = v_actor
        AND t.status = 'active'
        AND ta.status = 'active'
        AND ta.academic_year_id = p_academic_year_id
        AND cs.class_id = p_class_id
        AND (
          (p_stream_id IS NULL AND ta.stream_id IS NULL)
          OR ta.stream_id = p_stream_id
        )
    )
    INTO v_teacher_authorized;

    IF NOT v_teacher_authorized THEN
      RAISE EXCEPTION
        'You are not assigned to this class or stream.';
    END IF;

  END IF;


  IF NULLIF(btrim(p_title), '') IS NULL THEN
    RAISE EXCEPTION
      'Assessment title is required.';
  END IF;

  IF p_assessment_type NOT IN (
    'test',
    'quiz',
    'examination',
    'coursework',
    'project',
    'practical',
    'continuous_assessment',
    'other'
  ) THEN
    RAISE EXCEPTION
      'Invalid assessment type.';
  END IF;


  INSERT INTO public.assessments (
    school_id,
    academic_year_id,
    term_id,
    class_id,
    stream_id,
    title,
    assessment_type,
    assessment_date,
    description,
    status,
    created_by
  )
  VALUES (
    p_school_id,
    p_academic_year_id,
    p_term_id,
    p_class_id,
    p_stream_id,
    btrim(p_title),
    p_assessment_type,
    p_assessment_date,
    NULLIF(btrim(p_description), ''),
    'draft',
    v_actor
  )
  RETURNING id INTO v_assessment_id;

  RETURN v_assessment_id;

END;
$$;


-- ============================================
-- 6. ADD SUBJECT TO ASSESSMENT
-- ============================================

CREATE OR REPLACE FUNCTION
public.add_assessment_subject(
  p_school_id UUID,
  p_assessment_id UUID,
  p_class_subject_id UUID,
  p_max_score NUMERIC DEFAULT 100,
  p_grading_profile_id UUID DEFAULT NULL,
  p_instructions TEXT DEFAULT NULL,
  p_sort_order INTEGER DEFAULT 0
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_assessment RECORD;
  v_class_id UUID;
  v_subject_status TEXT;
  v_subject_id UUID;
  v_teacher_authorized BOOLEAN;
  v_new_subject_id UUID;
BEGIN

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;

  IF p_max_score IS NULL OR p_max_score <= 0 THEN
    RAISE EXCEPTION
      'Maximum score must be greater than zero.';
  END IF;

  IF p_sort_order < 0 THEN
    RAISE EXCEPTION
      'Sort order cannot be negative.';
  END IF;


  SELECT
    a.id,
    a.school_id,
    a.class_id,
    a.academic_year_id,
    a.stream_id,
    a.status
  INTO v_assessment
  FROM public.assessments a
  WHERE a.id = p_assessment_id
    AND a.school_id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'Assessment not found.';
  END IF;

  IF v_assessment.status <> 'draft' THEN
    RAISE EXCEPTION
      'Subjects can only be added to draft assessments.';
  END IF;


  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships m
    WHERE m.school_id = p_school_id
      AND m.user_id = v_actor
      AND m.status = 'active'
  ) THEN
    RAISE EXCEPTION
      'You are not an active member of this school.';
  END IF;


  SELECT cs.class_id, cs.status, cs.subject_id
  INTO v_class_id, v_subject_status, v_subject_id
  FROM public.class_subjects cs
  WHERE cs.id = p_class_subject_id
    AND cs.school_id = p_school_id;

  IF NOT FOUND
     OR v_class_id <> v_assessment.class_id
     OR v_subject_status <> 'active' THEN
    RAISE EXCEPTION
      'The selected subject is not active in this assessment class.';
  END IF;


  IF p_grading_profile_id IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.grading_profiles gp
       WHERE gp.id = p_grading_profile_id
         AND gp.school_id = p_school_id
         AND gp.status = 'active'
     ) THEN

    RAISE EXCEPTION
      'The selected grading profile is invalid or inactive.';

  END IF;


  IF NOT private.is_school_admin(p_school_id) THEN

    SELECT EXISTS (
      SELECT 1
      FROM public.teachers t
      JOIN public.teaching_assignments ta
        ON ta.teacher_id = t.id
       AND ta.school_id = t.school_id
      WHERE t.school_id = p_school_id
        AND t.user_id = v_actor
        AND t.status = 'active'
        AND ta.status = 'active'
        AND ta.teacher_id = t.id
        AND ta.class_subject_id = p_class_subject_id
        AND ta.academic_year_id = v_assessment.academic_year_id
        AND (
          (v_assessment.stream_id IS NULL AND ta.stream_id IS NULL)
          OR ta.stream_id = v_assessment.stream_id
        )
    )
    INTO v_teacher_authorized;

    IF NOT v_teacher_authorized THEN
      RAISE EXCEPTION
        'You are not assigned to this subject, class or stream.';
    END IF;

  END IF;


  INSERT INTO public.assessment_subjects (
    school_id,
    assessment_id,
    class_subject_id,
    grading_profile_id,
    max_score,
    instructions,
    sort_order
  )
  VALUES (
    p_school_id,
    p_assessment_id,
    p_class_subject_id,
    p_grading_profile_id,
    p_max_score,
    NULLIF(btrim(p_instructions), ''),
    p_sort_order
  )
  RETURNING id INTO v_new_subject_id;

  RETURN v_new_subject_id;

END;
$$;


-- ============================================
-- 7. PUBLISH OR ARCHIVE ASSESSMENT
-- ============================================

CREATE OR REPLACE FUNCTION
public.set_assessment_status(
  p_school_id UUID,
  p_assessment_id UUID,
  p_new_status TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_old_status TEXT;
  v_teacher_authorized BOOLEAN;
BEGIN

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;

  IF p_new_status NOT IN ('published', 'archived') THEN
    RAISE EXCEPTION
      'Allowed status changes are published or archived.';
  END IF;


  SELECT a.status
  INTO v_old_status
  FROM public.assessments a
  WHERE a.id = p_assessment_id
    AND a.school_id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'Assessment not found.';
  END IF;


  IF v_old_status = 'draft'
     AND p_new_status = 'published' THEN

    IF NOT private.is_school_admin(p_school_id) THEN

      SELECT EXISTS (
        SELECT 1
        FROM public.teachers t
        JOIN public.teaching_assignments ta
          ON ta.teacher_id = t.id
         AND ta.school_id = t.school_id
        JOIN public.assessment_subjects aps
          ON aps.class_subject_id = ta.class_subject_id
         AND aps.school_id = ta.school_id
        WHERE t.school_id = p_school_id
          AND t.user_id = v_actor
          AND t.status = 'active'
          AND ta.status = 'active'
          AND ta.academic_year_id = (
            SELECT a.academic_year_id
            FROM public.assessments a
            WHERE a.id = p_assessment_id
              AND a.school_id = p_school_id
          )
          AND aps.assessment_id = p_assessment_id
          AND aps.school_id = p_school_id
          AND EXISTS (
            SELECT 1
            FROM public.assessments a
            WHERE a.id = p_assessment_id
              AND a.school_id = p_school_id
              AND (
                (a.stream_id IS NULL AND ta.stream_id IS NULL)
                OR ta.stream_id = a.stream_id
              )
          )
      )
      INTO v_teacher_authorized;

      IF NOT v_teacher_authorized THEN
        RAISE EXCEPTION
          'You are not authorized to publish this assessment.';
      END IF;

    END IF;


    IF NOT EXISTS (
      SELECT 1
      FROM public.assessment_subjects aps
      WHERE aps.assessment_id = p_assessment_id
        AND aps.school_id = p_school_id
    ) THEN
      RAISE EXCEPTION
        'Add at least one subject before publishing.';
    END IF;

  ELSIF v_old_status = 'published'
        AND p_new_status = 'archived' THEN

    IF NOT private.is_school_admin(p_school_id) THEN
      RAISE EXCEPTION
        'Only school administrators can archive published assessments.';
    END IF;

  ELSE
    RAISE EXCEPTION
      'This assessment status transition is not allowed.';
  END IF;


  UPDATE public.assessments
  SET
    status = p_new_status,
    updated_at = now()
  WHERE id = p_assessment_id
    AND school_id = p_school_id;

  RETURN p_assessment_id;

END;
$$;


-- ============================================
-- 8. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.create_school_assessment(
  UUID, UUID, UUID, UUID, TEXT, TEXT, DATE, TEXT, UUID
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.create_school_assessment(
  UUID, UUID, UUID, UUID, TEXT, TEXT, DATE, TEXT, UUID
)
TO authenticated;


REVOKE ALL ON FUNCTION
public.add_assessment_subject(
  UUID, UUID, UUID, NUMERIC, UUID, TEXT, INTEGER
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.add_assessment_subject(
  UUID, UUID, UUID, NUMERIC, UUID, TEXT, INTEGER
)
TO authenticated;


REVOKE ALL ON FUNCTION
public.set_assessment_status(
  UUID, UUID, TEXT
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.set_assessment_status(
  UUID, UUID, TEXT
)
TO authenticated;


REVOKE ALL ON FUNCTION
public.validate_assessment_configuration()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.protect_published_assessment()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.protect_published_assessment_subject()
FROM PUBLIC, anon, authenticated;


-- ============================================
-- 9. DOCUMENTATION
-- ============================================

COMMENT ON COLUMN public.assessments.stream_id IS
'Optional stream for stream-specific assessments. NULL means a whole-class assessment.';

COMMENT ON FUNCTION public.create_school_assessment(
  UUID, UUID, UUID, UUID, TEXT, TEXT, DATE, TEXT, UUID
) IS
'Creates a draft assessment for an authorized school administrator or assigned teacher.';

COMMENT ON FUNCTION public.add_assessment_subject(
  UUID, UUID, UUID, NUMERIC, UUID, TEXT, INTEGER
) IS
'Adds an active class subject to a draft assessment after checking teacher assignment permissions.';

COMMENT ON FUNCTION public.set_assessment_status(
  UUID, UUID, TEXT
) IS
'Publishes a draft assessment or allows a school administrator to archive a published assessment.';


COMMIT;

-- ============================================
-- END MIGRATION 017
-- ============================================
