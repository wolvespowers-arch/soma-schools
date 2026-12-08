
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 011: TEACHER HANDOVER FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION public.transfer_teacher_responsibilities(
  p_school_id UUID,
  p_departing_teacher_id UUID,
  p_replacement_teacher_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_departing_user UUID;
  v_replacement_user UUID;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION 'Only authorized school administrators can perform handovers';
  END IF;

  IF p_departing_teacher_id = p_replacement_teacher_id THEN
    RAISE EXCEPTION 'A teacher cannot replace themselves';
  END IF;

  -- Lock both teacher records during the transfer.
  SELECT user_id
  INTO v_departing_user
  FROM public.teachers
  WHERE id = p_departing_teacher_id
    AND school_id = p_school_id
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Departing teacher not found or not active';
  END IF;

  SELECT user_id
  INTO v_replacement_user
  FROM public.teachers
  WHERE id = p_replacement_teacher_id
    AND school_id = p_school_id
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Replacement teacher not found or not active';
  END IF;

  IF v_departing_user IS NULL OR v_replacement_user IS NULL THEN
    RAISE EXCEPTION 'Both teachers must have linked user accounts';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships
    WHERE school_id = p_school_id
      AND user_id = v_departing_user
      AND role = 'teacher'
      AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Departing teacher does not have an active teacher membership';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships
    WHERE school_id = p_school_id
      AND user_id = v_replacement_user
      AND role IN ('teacher', 'head_teacher')
      AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Replacement must have an active teacher or headteacher membership';
  END IF;

  -- Preserve old assignments by marking them inactive.
  UPDATE public.teaching_assignments
  SET status = 'inactive'
  WHERE school_id = p_school_id
    AND teacher_id = p_departing_teacher_id
    AND status = 'active';

  -- Create replacement assignments without duplicating
  -- assignments the replacement already has.
  INSERT INTO public.teaching_assignments (
    school_id,
    teacher_id,
    class_subject_id,
    stream_id,
    status,
    academic_year_id
  )
  SELECT
    old.school_id,
    p_replacement_teacher_id,
    old.class_subject_id,
    old.stream_id,
    'active',
    old.academic_year_id
  FROM public.teaching_assignments old
  WHERE old.school_id = p_school_id
    AND old.teacher_id = p_departing_teacher_id
    AND old.status = 'inactive'
    AND NOT EXISTS (
      SELECT 1
      FROM public.teaching_assignments existing
      WHERE existing.school_id = old.school_id
        AND existing.teacher_id = p_replacement_teacher_id
        AND existing.class_subject_id = old.class_subject_id
        AND existing.academic_year_id = old.academic_year_id
        AND existing.status = 'active'
        AND existing.stream_id IS NOT DISTINCT FROM old.stream_id
    );

  -- Mark the departing staff record as left.
  UPDATE public.teachers
  SET status = 'left'
  WHERE id = p_departing_teacher_id
    AND school_id = p_school_id;

  -- Suspend access to this school only.
  UPDATE public.school_memberships
  SET status = 'suspended'
  WHERE school_id = p_school_id
    AND user_id = v_departing_user
    AND role = 'teacher'
    AND status = 'active';

  -- Record the completed handover.
  INSERT INTO public.staff_handovers (
    school_id,
    departing_user_id,
    replacement_user_id,
    departing_role,
    replacement_role,
    handover_type,
    reason,
    status,
    performed_by,
    completed_at
  )
  VALUES (
    p_school_id,
    v_departing_user,
    v_replacement_user,
    'teacher',
    'teacher',
    'transfer_and_deactivate',
    p_reason,
    'completed',
    v_actor,
    NOW()
  )
  RETURNING id INTO v_handover_id;

  RETURN v_handover_id;
END;
$$;

REVOKE ALL ON FUNCTION public.transfer_teacher_responsibilities(
  UUID, UUID, UUID, TEXT
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.transfer_teacher_responsibilities(
  UUID, UUID, UUID, TEXT
) FROM anon;

GRANT EXECUTE ON FUNCTION public.transfer_teacher_responsibilities(
  UUID, UUID, UUID, TEXT
) TO authenticated;
