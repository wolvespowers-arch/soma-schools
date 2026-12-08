
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 016
-- TEACHER ASSIGNMENTS AND PERMISSIONS
-- ============================================

BEGIN;

-- ============================================
-- 1. PROTECT ASSIGNMENT RELATIONSHIPS
-- ============================================

-- Assignments must not disappear when a teacher
-- record is deleted.

ALTER TABLE public.teaching_assignments
DROP CONSTRAINT teaching_assignments_teacher_id_school_id_fkey;

ALTER TABLE public.teaching_assignments
ADD CONSTRAINT teaching_assignments_teacher_id_school_id_fkey
FOREIGN KEY (teacher_id, school_id)
REFERENCES public.teachers(id, school_id)
ON DELETE RESTRICT;


-- Assignments must not disappear when a
-- class-subject relationship is deleted.

ALTER TABLE public.teaching_assignments
DROP CONSTRAINT teaching_assignments_class_subject_id_school_id_fkey;

ALTER TABLE public.teaching_assignments
ADD CONSTRAINT teaching_assignments_class_subject_id_school_id_fkey
FOREIGN KEY (class_subject_id, school_id)
REFERENCES public.class_subjects(id, school_id)
ON DELETE RESTRICT;


-- ============================================
-- 2. PREVENT DUPLICATE ACTIVE ASSIGNMENTS
-- ============================================

CREATE UNIQUE INDEX IF NOT EXISTS
teaching_assignments_unique_active_teacher_scope
ON public.teaching_assignments (
  school_id,
  academic_year_id,
  teacher_id,
  class_subject_id,
  (COALESCE(
    stream_id,
    '00000000-0000-0000-0000-000000000000'::uuid
  ))
)
WHERE status = 'active';


-- ============================================
-- 3. MANAGEMENT INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS
idx_teaching_assignments_teacher_year
ON public.teaching_assignments (
  school_id,
  teacher_id,
  academic_year_id,
  status
);

CREATE INDEX IF NOT EXISTS
idx_teaching_assignments_class_subject
ON public.teaching_assignments (
  school_id,
  class_subject_id,
  academic_year_id,
  status
);

CREATE INDEX IF NOT EXISTS
idx_teaching_assignments_stream
ON public.teaching_assignments (
  school_id,
  stream_id,
  status
);


-- ============================================
-- 4. ASSIGNMENT HISTORY
-- ============================================

CREATE TABLE IF NOT EXISTS
public.teaching_assignment_events (

  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  school_id UUID NOT NULL,

  assignment_id UUID NOT NULL,

  action TEXT NOT NULL
    CHECK (action IN (
      'assigned',
      'deactivated',
      'reactivated'
    )),

  reason TEXT,

  performed_by UUID
    REFERENCES auth.users(id) ON DELETE SET NULL,

  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT teaching_assignment_events_assignment_fkey
    FOREIGN KEY (assignment_id, school_id)
    REFERENCES public.teaching_assignments(id, school_id)
    ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS
idx_teaching_assignment_events_assignment
ON public.teaching_assignment_events (
  school_id,
  assignment_id,
  created_at DESC
);


-- ============================================
-- 5. HISTORY ACCESS CONTROL
-- ============================================

ALTER TABLE public.teaching_assignment_events
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS
teaching_assignment_events_admin_select
ON public.teaching_assignment_events;

CREATE POLICY teaching_assignment_events_admin_select
ON public.teaching_assignment_events
FOR SELECT
TO authenticated
USING (
  (SELECT private.is_school_admin(school_id))
);

REVOKE ALL PRIVILEGES
ON TABLE public.teaching_assignment_events
FROM PUBLIC, anon, authenticated;

GRANT SELECT
ON TABLE public.teaching_assignment_events
TO authenticated;


-- ============================================
-- 6. PROTECT ASSIGNMENT IDENTITY
-- ============================================

CREATE OR REPLACE FUNCTION
public.protect_teaching_assignment_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN

  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION
      'Teaching assignments cannot be permanently deleted. Deactivate them instead.';
  END IF;

  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.school_id IS DISTINCT FROM OLD.school_id
     OR NEW.teacher_id IS DISTINCT FROM OLD.teacher_id
     OR NEW.class_subject_id IS DISTINCT FROM OLD.class_subject_id
     OR NEW.academic_year_id IS DISTINCT FROM OLD.academic_year_id
     OR NEW.stream_id IS DISTINCT FROM OLD.stream_id THEN

    RAISE EXCEPTION
      'Assignment identity cannot be changed. Deactivate the old assignment and create a new one.';
  END IF;

  RETURN NEW;

END;
$$;

DROP TRIGGER IF EXISTS
protect_teaching_assignment_identity
ON public.teaching_assignments;

CREATE TRIGGER protect_teaching_assignment_identity
BEFORE UPDATE OR DELETE
ON public.teaching_assignments
FOR EACH ROW
EXECUTE FUNCTION
public.protect_teaching_assignment_identity();


-- ============================================
-- 7. VALIDATE ACTIVE ASSIGNMENTS
-- ============================================

CREATE OR REPLACE FUNCTION
public.validate_teaching_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_teacher_status TEXT;
  v_subject_status TEXT;
  v_class_id UUID;
  v_stream_class_id UUID;
  v_stream_status TEXT;
BEGIN

  IF NEW.status <> 'active' THEN
    RETURN NEW;
  END IF;


  SELECT t.status
  INTO v_teacher_status
  FROM public.teachers t
  WHERE t.id = NEW.teacher_id
    AND t.school_id = NEW.school_id;

  IF NOT FOUND OR v_teacher_status <> 'active' THEN
    RAISE EXCEPTION
      'Only active teachers can receive active assignments.';
  END IF;


  SELECT
    cs.status,
    cs.class_id
  INTO
    v_subject_status,
    v_class_id
  FROM public.class_subjects cs
  WHERE cs.id = NEW.class_subject_id
    AND cs.school_id = NEW.school_id;

  IF NOT FOUND OR v_subject_status <> 'active' THEN
    RAISE EXCEPTION
      'The class-subject assignment must be active.';
  END IF;


  IF NEW.stream_id IS NOT NULL THEN

    SELECT
      st.class_id,
      st.status
    INTO
      v_stream_class_id,
      v_stream_status
    FROM public.streams st
    WHERE st.id = NEW.stream_id
      AND st.school_id = NEW.school_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION
        'The selected stream does not belong to this school.';
    END IF;

    IF v_stream_class_id <> v_class_id THEN
      RAISE EXCEPTION
        'The selected stream does not belong to the assigned class.';
    END IF;

    IF v_stream_status <> 'active' THEN
      RAISE EXCEPTION
        'An inactive stream cannot receive an active teaching assignment.';
    END IF;

  END IF;

  RETURN NEW;

END;
$$;

DROP TRIGGER IF EXISTS
validate_teaching_assignment
ON public.teaching_assignments;

CREATE TRIGGER validate_teaching_assignment
BEFORE INSERT OR UPDATE
ON public.teaching_assignments
FOR EACH ROW
EXECUTE FUNCTION
public.validate_teaching_assignment();


-- ============================================
-- 8. ASSIGN TEACHER TO CLASS AND SUBJECT
-- ============================================

CREATE OR REPLACE FUNCTION
public.assign_teacher_to_class_subject(
  p_school_id UUID,
  p_teacher_id UUID,
  p_class_subject_id UUID,
  p_academic_year_id UUID,
  p_stream_id UUID DEFAULT NULL,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_assignment_id UUID;
BEGIN

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION
      'Authentication is required.';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION
      'You are not authorized to manage teaching assignments.';
  END IF;


  INSERT INTO public.teaching_assignments (
    school_id,
    teacher_id,
    class_subject_id,
    academic_year_id,
    stream_id,
    status
  )
  VALUES (
    p_school_id,
    p_teacher_id,
    p_class_subject_id,
    p_academic_year_id,
    p_stream_id,
    'active'
  )
  RETURNING id INTO v_assignment_id;


  INSERT INTO public.teaching_assignment_events (
    school_id,
    assignment_id,
    action,
    reason,
    performed_by
  )
  VALUES (
    p_school_id,
    v_assignment_id,
    'assigned',
    NULLIF(btrim(p_reason), ''),
    v_actor
  );

  RETURN v_assignment_id;

END;
$$;


-- ============================================
-- 9. ACTIVATE OR DEACTIVATE ASSIGNMENT
-- ============================================

CREATE OR REPLACE FUNCTION
public.set_teaching_assignment_status(
  p_school_id UUID,
  p_assignment_id UUID,
  p_new_status TEXT,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_old_status TEXT;
BEGIN

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION
      'Authentication is required.';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION
      'You are not authorized to manage teaching assignments.';
  END IF;

  IF p_new_status NOT IN ('active', 'inactive') THEN
    RAISE EXCEPTION
      'Status must be active or inactive.';
  END IF;


  SELECT ta.status
  INTO v_old_status
  FROM public.teaching_assignments ta
  WHERE ta.id = p_assignment_id
    AND ta.school_id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'Teaching assignment not found.';
  END IF;

  IF v_old_status = p_new_status THEN
    RAISE EXCEPTION
      'The assignment already has this status.';
  END IF;


  UPDATE public.teaching_assignments
  SET status = p_new_status
  WHERE id = p_assignment_id
    AND school_id = p_school_id;


  INSERT INTO public.teaching_assignment_events (
    school_id,
    assignment_id,
    action,
    reason,
    performed_by
  )
  VALUES (
    p_school_id,
    p_assignment_id,
    CASE
      WHEN p_new_status = 'inactive'
        THEN 'deactivated'
      ELSE 'reactivated'
    END,
    NULLIF(btrim(p_reason), ''),
    v_actor
  );

  RETURN p_assignment_id;

END;
$$;


-- ============================================
-- 10. TEACHER ASSIGNMENT ACCESS CHECK
-- ============================================

CREATE OR REPLACE FUNCTION
private.is_assigned_teacher(
  p_school_id UUID,
  p_class_subject_id UUID,
  p_academic_year_id UUID,
  p_stream_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.school_memberships m
    JOIN public.teachers t
      ON t.user_id = m.user_id
     AND t.school_id = m.school_id
    JOIN public.teaching_assignments ta
      ON ta.teacher_id = t.id
     AND ta.school_id = t.school_id
    WHERE m.school_id = p_school_id
      AND m.user_id = (SELECT auth.uid())
      AND m.status = 'active'
      AND m.role IN ('teacher', 'head_teacher')
      AND t.status = 'active'
      AND ta.status = 'active'
      AND ta.class_subject_id = p_class_subject_id
      AND ta.academic_year_id = p_academic_year_id
      AND ta.stream_id IS NOT DISTINCT FROM p_stream_id
  );
$$;


-- ============================================
-- 11. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.assign_teacher_to_class_subject(
  UUID, UUID, UUID, UUID, UUID, TEXT
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.assign_teacher_to_class_subject(
  UUID, UUID, UUID, UUID, UUID, TEXT
)
TO authenticated;


REVOKE ALL ON FUNCTION
public.set_teaching_assignment_status(
  UUID, UUID, TEXT, TEXT
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.set_teaching_assignment_status(
  UUID, UUID, TEXT, TEXT
)
TO authenticated;


REVOKE ALL ON FUNCTION
public.protect_teaching_assignment_identity()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.validate_teaching_assignment()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
private.is_assigned_teacher(
  UUID, UUID, UUID, UUID
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
private.is_assigned_teacher(
  UUID, UUID, UUID, UUID
)
TO authenticated;


-- ============================================
-- 12. DOCUMENTATION
-- ============================================

COMMENT ON TABLE public.teaching_assignment_events IS
'Records teacher assignment creation, deactivation and reactivation events.';

COMMENT ON FUNCTION
public.assign_teacher_to_class_subject(
  UUID, UUID, UUID, UUID, UUID, TEXT
) IS
'Creates a validated teaching assignment for a teacher, class subject, academic year and optional stream.';

COMMENT ON FUNCTION
public.set_teaching_assignment_status(
  UUID, UUID, TEXT, TEXT
) IS
'Activates or deactivates a teaching assignment while preserving its history.';

COMMENT ON FUNCTION
private.is_assigned_teacher(
  UUID, UUID, UUID, UUID
) IS
'Checks whether the signed-in teacher has an active assignment for the specified school, class subject, academic year and stream.';


COMMIT;

-- ============================================
-- END MIGRATION 016
-- ============================================
