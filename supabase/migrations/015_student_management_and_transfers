
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 015
-- STUDENT MANAGEMENT AND CLASS TRANSFERS
-- ============================================

BEGIN;

-- ============================================
-- 1. STUDENT TRANSFER HISTORY
-- ============================================

CREATE TABLE IF NOT EXISTS public.student_transfer_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  school_id UUID NOT NULL
    REFERENCES public.schools(id) ON DELETE RESTRICT,

  student_id UUID NOT NULL,

  from_class_id UUID NOT NULL,
  to_class_id UUID NOT NULL,

  from_stream_id UUID,
  to_stream_id UUID,

  reason TEXT,

  performed_by UUID NOT NULL
    REFERENCES auth.users(id) ON DELETE RESTRICT,

  transferred_at TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT student_transfer_history_id_school_key
    UNIQUE (id, school_id),

  CONSTRAINT student_transfer_history_student_fkey
    FOREIGN KEY (student_id, school_id)
    REFERENCES public.students(id, school_id)
    ON DELETE RESTRICT,

  CONSTRAINT student_transfer_history_from_class_fkey
    FOREIGN KEY (from_class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT,

  CONSTRAINT student_transfer_history_to_class_fkey
    FOREIGN KEY (to_class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT,

  CONSTRAINT student_transfer_history_from_stream_fkey
    FOREIGN KEY (from_stream_id, from_class_id, school_id)
    REFERENCES public.streams(id, class_id, school_id)
    ON DELETE RESTRICT,

  CONSTRAINT student_transfer_history_to_stream_fkey
    FOREIGN KEY (to_stream_id, to_class_id, school_id)
    REFERENCES public.streams(id, class_id, school_id)
    ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_student_transfer_history_student
ON public.student_transfer_history
(school_id, student_id, transferred_at DESC);

CREATE INDEX IF NOT EXISTS idx_student_transfer_history_performed_by
ON public.student_transfer_history
(school_id, performed_by);


-- ============================================
-- 2. TRANSFER HISTORY ACCESS CONTROL
-- ============================================

ALTER TABLE public.student_transfer_history
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS student_transfer_history_admin_select
ON public.student_transfer_history;

CREATE POLICY student_transfer_history_admin_select
ON public.student_transfer_history
FOR SELECT
TO authenticated
USING (
  (SELECT private.is_school_admin(school_id))
);

REVOKE ALL PRIVILEGES
ON TABLE public.student_transfer_history
FROM PUBLIC, anon, authenticated;

GRANT SELECT
ON TABLE public.student_transfer_history
TO authenticated;


-- ============================================
-- 3. PROTECT TRANSFER HISTORY
-- ============================================

CREATE OR REPLACE FUNCTION
public.prevent_student_transfer_history_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION
    'Student transfer history cannot be edited or deleted.';
END;
$$;

DROP TRIGGER IF EXISTS protect_student_transfer_history
ON public.student_transfer_history;

CREATE TRIGGER protect_student_transfer_history
BEFORE UPDATE OR DELETE
ON public.student_transfer_history
FOR EACH ROW
EXECUTE FUNCTION
public.prevent_student_transfer_history_changes();


-- ============================================
-- 4. PREVENT PERMANENT STUDENT DELETION
-- ============================================

CREATE OR REPLACE FUNCTION
public.prevent_student_permanent_deletion()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION
    'Students cannot be permanently deleted. Change their status to inactive, transferred or graduated instead.';
END;
$$;

DROP TRIGGER IF EXISTS prevent_student_deletion
ON public.students;

CREATE TRIGGER prevent_student_deletion
BEFORE DELETE
ON public.students
FOR EACH ROW
EXECUTE FUNCTION
public.prevent_student_permanent_deletion();


-- ============================================
-- 5. TRANSFER STUDENT FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION public.transfer_student(
  p_school_id UUID,
  p_student_id UUID,
  p_new_class_id UUID,
  p_new_stream_id UUID DEFAULT NULL,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_old_class_id UUID;
  v_old_stream_id UUID;
  v_student_status TEXT;
  v_target_class_status TEXT;
  v_target_stream_class_id UUID;
  v_target_stream_status TEXT;
  v_transfer_id UUID;
BEGIN

  -- Verify the signed-in user.

  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;


  -- Only authorized school administrators can transfer students.

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION
      'You are not authorized to transfer students in this school.';
  END IF;


  -- Lock the student record during the transfer.

  SELECT
    s.class_id,
    s.stream_id,
    s.status
  INTO
    v_old_class_id,
    v_old_stream_id,
    v_student_status
  FROM public.students s
  WHERE s.id = p_student_id
    AND s.school_id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'Student not found in this school.';
  END IF;


  IF v_student_status <> 'active' THEN
    RAISE EXCEPTION
      'Only active students can be transferred.';
  END IF;


  -- Validate the destination class.

  SELECT c.status
  INTO v_target_class_status
  FROM public.classes c
  WHERE c.id = p_new_class_id
    AND c.school_id = p_school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'The destination class does not belong to this school.';
  END IF;

  IF v_target_class_status <> 'active' THEN
    RAISE EXCEPTION
      'The destination class is inactive.';
  END IF;


  -- Validate the destination stream when supplied.

  IF p_new_stream_id IS NOT NULL THEN

    SELECT
      st.class_id,
      st.status
    INTO
      v_target_stream_class_id,
      v_target_stream_status
    FROM public.streams st
    WHERE st.id = p_new_stream_id
      AND st.school_id = p_school_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION
        'The destination stream does not belong to this school.';
    END IF;

    IF v_target_stream_class_id <> p_new_class_id THEN
      RAISE EXCEPTION
        'The selected stream does not belong to the destination class.';
    END IF;

    IF v_target_stream_status <> 'active' THEN
      RAISE EXCEPTION
        'The destination stream is inactive.';
    END IF;

  END IF;


  -- Prevent unnecessary transfers.

  IF v_old_class_id = p_new_class_id
     AND v_old_stream_id IS NOT DISTINCT FROM p_new_stream_id THEN
    RAISE EXCEPTION
      'The student is already in the selected class and stream.';
  END IF;


  -- Update the student's current placement.

  UPDATE public.students
  SET
    class_id = p_new_class_id,
    stream_id = p_new_stream_id,
    updated_at = now()
  WHERE id = p_student_id
    AND school_id = p_school_id;


  -- Record the previous and new placement.

  INSERT INTO public.student_transfer_history (
    school_id,
    student_id,
    from_class_id,
    to_class_id,
    from_stream_id,
    to_stream_id,
    reason,
    performed_by
  )
  VALUES (
    p_school_id,
    p_student_id,
    v_old_class_id,
    p_new_class_id,
    v_old_stream_id,
    p_new_stream_id,
    NULLIF(btrim(p_reason), ''),
    v_actor
  )
  RETURNING id INTO v_transfer_id;


  RETURN v_transfer_id;

END;
$$;


-- ============================================
-- 6. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION public.transfer_student(
  UUID, UUID, UUID, UUID, TEXT
) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.transfer_student(
  UUID, UUID, UUID, UUID, TEXT
) TO authenticated;

REVOKE ALL ON FUNCTION
public.prevent_student_transfer_history_changes()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.prevent_student_permanent_deletion()
FROM PUBLIC, anon, authenticated;


-- ============================================
-- 7. DOCUMENTATION
-- ============================================

COMMENT ON TABLE public.student_transfer_history IS
'Immutable record of student class and stream transfers.';

COMMENT ON FUNCTION public.transfer_student(
  UUID, UUID, UUID, UUID, TEXT
) IS
'Transfers an active student to another active class or stream and records the previous placement.';

COMMENT ON COLUMN public.students.status IS
'Student status: active, inactive, transferred or graduated. Historical academic records are preserved.';


COMMIT;

-- ============================================
-- END MIGRATION 015
-- ============================================
