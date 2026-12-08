-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 011: TEACHER HANDOVER
-- ============================================

-- ============================================
-- TEACHER RESPONSIBILITY TRANSFER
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
  v_replacement_role TEXT;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION 'School administrator permission required';
  END IF;

  IF p_departing_teacher_id = p_replacement_teacher_id THEN
    RAISE EXCEPTION 'A teacher cannot replace themselves';
  END IF;

  SELECT user_id
  INTO v_departing_user
  FROM public.teachers
  WHERE id = p_departing_teacher_id
    AND school_id = p_school_id
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND OR v_departing_user IS NULL THEN
    RAISE EXCEPTION 'Active departing teacher with linked account not found';
  END IF;

  SELECT user_id
  INTO v_replacement_user
  FROM public.teachers
  WHERE id = p_replacement_teacher_id
    AND school_id = p_school_id
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND OR v_replacement_user IS NULL THEN
    RAISE EXCEPTION 'Active replacement teacher with linked account not found';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships
    WHERE school_id = p_school_id
      AND user_id = v_departing_user
      AND role = 'teacher'
      AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Departing teacher membership is not active';
  END IF;

  SELECT role
  INTO v_replacement_role
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = v_replacement_user
    AND role IN ('teacher', 'head_teacher')
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Replacement must have an active teacher or headteacher membership';
  END IF;

  -- Copy active assignments only.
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
    AND old.status = 'active'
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

  -- Preserve the departing teacher's assignment history.
  UPDATE public.teaching_assignments
  SET status = 'inactive'
  WHERE school_id = p_school_id
    AND teacher_id = p_departing_teacher_id
    AND status = 'active';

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
    v_replacement_role,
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

-- ============================================
-- HEADTEACHER REPLACEMENT — IMPROVED VERSION
-- ============================================

CREATE OR REPLACE FUNCTION public.replace_headteacher(
  p_school_id UUID,
  p_departing_user_id UUID,
  p_replacement_user_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_departing_teacher_id UUID;
  v_replacement_teacher_id UUID;
  v_active_assignments INTEGER;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION 'Only an owner or school administrator can replace a headteacher';
  END IF;

  IF p_departing_user_id = p_replacement_user_id THEN
    RAISE EXCEPTION 'A headteacher cannot replace themselves';
  END IF;

  -- Lock and verify departing headteacher.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = 'head_teacher'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active departing headteacher not found';
  END IF;

  -- Lock and verify replacement teacher.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'teacher'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Replacement must be an active teacher in this school';
  END IF;

  -- Find departing headteacher's linked staff record.
  SELECT id
  INTO v_departing_teacher_id
  FROM public.teachers
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND status = 'active'
  FOR UPDATE;

  IF v_departing_teacher_id IS NOT NULL THEN

    SELECT COUNT(*)
    INTO v_active_assignments
    FROM public.teaching_assignments
    WHERE school_id = p_school_id
      AND teacher_id = v_departing_teacher_id
      AND status = 'active';

    -- Find replacement's linked staff record.
    SELECT id
    INTO v_replacement_teacher_id
    FROM public.teachers
    WHERE school_id = p_school_id
      AND user_id = p_replacement_user_id
      AND status = 'active'
    FOR UPDATE;

    IF v_active_assignments > 0
       AND v_replacement_teacher_id IS NULL THEN
      RAISE EXCEPTION
        'Replacement needs an active teacher staff record before assignments can be transferred';
    END IF;

    IF v_replacement_teacher_id IS NOT NULL THEN

      -- Copy active assignments without duplicating existing ones.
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
        v_replacement_teacher_id,
        old.class_subject_id,
        old.stream_id,
        'active',
        old.academic_year_id
      FROM public.teaching_assignments old
      WHERE old.school_id = p_school_id
        AND old.teacher_id = v_departing_teacher_id
        AND old.status = 'active'
        AND NOT EXISTS (
          SELECT 1
          FROM public.teaching_assignments existing
          WHERE existing.school_id = old.school_id
            AND existing.teacher_id = v_replacement_teacher_id
            AND existing.class_subject_id = old.class_subject_id
            AND existing.academic_year_id = old.academic_year_id
            AND existing.status = 'active'
            AND existing.stream_id IS NOT DISTINCT FROM old.stream_id
        );

    END IF;

    -- Preserve old assignment records as inactive.
    UPDATE public.teaching_assignments
    SET status = 'inactive'
    WHERE school_id = p_school_id
      AND teacher_id = v_departing_teacher_id
      AND status = 'active';

    UPDATE public.teachers
    SET status = 'left'
    WHERE id = v_departing_teacher_id
      AND school_id = p_school_id;

  END IF;

  -- Promote replacement.
  UPDATE public.school_memberships
  SET role = 'head_teacher'
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'teacher'
    AND status = 'active';

  -- Suspend departing headteacher's access to this school.
  UPDATE public.school_memberships
  SET status = 'suspended'
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = 'head_teacher'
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
    p_departing_user_id,
    p_replacement_user_id,
    'head_teacher',
    'head_teacher',
    'role_replacement',
    p_reason,
    'completed',
    v_actor,
    NOW()
  )
  RETURNING id INTO v_handover_id;

  RETURN v_handover_id;
END;
$$;

REVOKE ALL ON FUNCTION public.replace_headteacher(
  UUID, UUID, UUID, TEXT
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.replace_headteacher(
  UUID, UUID, UUID, TEXT
) FROM anon;

GRANT EXECUTE ON FUNCTION public.replace_headteacher(
  UUID, UUID, UUID, TEXT
) TO authenticated;


    


--
-- ============================================
-- SCHOOL ADMINISTRATOR REPLACEMENT
-- ============================================

CREATE OR REPLACE FUNCTION public.replace_school_admin(
  p_school_id UUID,
  p_departing_user_id UUID,
  p_replacement_user_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  -- Only the school owner may replace an administrator.
  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships
    WHERE school_id = p_school_id
      AND user_id = v_actor
      AND role = 'owner'
      AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Only the school owner can replace an administrator';
  END IF;

  IF p_departing_user_id = p_replacement_user_id THEN
    RAISE EXCEPTION 'An administrator cannot replace themselves';
  END IF;

  -- Verify departing administrator.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = 'school_admin'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active departing administrator not found';
  END IF;

  -- Replacement must already be an active teacher.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'teacher'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Replacement must be an active teacher';
  END IF;

  -- Promote replacement.
  UPDATE public.school_memberships
  SET role = 'school_admin'
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'teacher'
    AND status = 'active';

  -- Suspend departing administrator.
  UPDATE public.school_memberships
  SET status = 'suspended'
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = 'school_admin'
    AND status = 'active';

  -- Record the administrator handover.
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
    p_departing_user_id,
    p_replacement_user_id,
    'school_admin',
    'school_admin',
    'role_replacement',
    p_reason,
    'completed',
    v_actor,
    NOW()
  )
  RETURNING id INTO v_handover_id;

  RETURN v_handover_id;
END;
$$;

REVOKE ALL ON FUNCTION public.replace_school_admin(
  UUID, UUID, UUID, TEXT
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.replace_school_admin(
  UUID, UUID, UUID, TEXT
) FROM anon;

GRANT EXECUTE ON FUNCTION public.replace_school_admin(
  UUID, UUID, UUID, TEXT
) TO authenticated;

-- ============================================
-- SCHOOL OWNERSHIP TRANSFER
-- ============================================

CREATE OR REPLACE FUNCTION public.transfer_school_ownership(
  p_school_id UUID,
  p_replacement_user_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF v_actor = p_replacement_user_id THEN
    RAISE EXCEPTION 'You cannot transfer ownership to yourself';
  END IF;

  -- Lock the school to prevent simultaneous ownership transfers.
  PERFORM 1
  FROM public.schools
  WHERE id = p_school_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'School not found';
  END IF;

  -- Only the current active owner can transfer ownership.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = v_actor
    AND role = 'owner'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Only the active school owner can transfer ownership';
  END IF;

  -- Replacement must be an active school administrator.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'school_admin'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Replacement must be an active school administrator';
  END IF;

  -- Promote replacement.
  UPDATE public.school_memberships
  SET role = 'owner'
  WHERE school_id = p_school_id
    AND user_id = p_replacement_user_id
    AND role = 'school_admin'
    AND status = 'active';

  -- Former owner retains administrator access.
  UPDATE public.school_memberships
  SET role = 'school_admin'
  WHERE school_id = p_school_id
    AND user_id = v_actor
    AND role = 'owner'
    AND status = 'active';

  -- Record ownership transfer.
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
    v_actor,
    p_replacement_user_id,
    'owner',
    'owner',
    'ownership_transfer',
    p_reason,
    'completed',
    v_actor,
    NOW()
  )
  RETURNING id INTO v_handover_id;

  RETURN v_handover_id;
END;
$$;

REVOKE ALL ON FUNCTION public.transfer_school_ownership(
  UUID, UUID, TEXT
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.transfer_school_ownership(
  UUID, UUID, TEXT
) FROM anon;

GRANT EXECUTE ON FUNCTION public.transfer_school_ownership(
  UUID, UUID, TEXT
) TO authenticated;

-- ============================================
-- STAFF DEPARTURE WITHOUT REPLACEMENT
-- ============================================

CREATE OR REPLACE FUNCTION public.deactivate_school_staff(
  p_school_id UUID,
  p_departing_user_id UUID,
  p_departing_role TEXT,
  p_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID;
  v_teacher_id UUID;
  v_handover_id UUID;
BEGIN
  v_actor := auth.uid();

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_departing_role NOT IN (
    'teacher',
    'head_teacher',
    'school_admin'
  ) THEN
    RAISE EXCEPTION 'Invalid staff role for this operation';
  END IF;

  IF v_actor = p_departing_user_id THEN
    RAISE EXCEPTION 'You cannot deactivate your own membership through this function';
  END IF;

  -- School owner or administrator must authorize the departure.
  IF NOT private.is_school_admin(p_school_id) THEN
    RAISE EXCEPTION 'School administrator permission required';
  END IF;

  -- Only the owner may deactivate a school administrator.
  IF p_departing_role = 'school_admin'
     AND NOT EXISTS (
       SELECT 1
       FROM public.school_memberships
       WHERE school_id = p_school_id
         AND user_id = v_actor
         AND role = 'owner'
         AND status = 'active'
     )
  THEN
    RAISE EXCEPTION 'Only the school owner can deactivate a school administrator';
  END IF;

  -- Lock and verify the departing membership.
  PERFORM 1
  FROM public.school_memberships
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = p_departing_role
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active staff membership not found';
  END IF;

  -- Find a linked teacher record for teaching staff.
  IF p_departing_role IN ('teacher', 'head_teacher') THEN

    SELECT id
    INTO v_teacher_id
    FROM public.teachers
    WHERE school_id = p_school_id
      AND user_id = p_departing_user_id
      AND status = 'active'
    FOR UPDATE;

    IF v_teacher_id IS NOT NULL THEN

      -- Preserve assignments but deactivate them.
      UPDATE public.teaching_assignments
      SET status = 'inactive'
      WHERE school_id = p_school_id
        AND teacher_id = v_teacher_id
        AND status = 'active';

      UPDATE public.teachers
      SET status = 'left'
      WHERE id = v_teacher_id
        AND school_id = p_school_id;

    END IF;
  END IF;

  -- Suspend access to this school only.
  UPDATE public.school_memberships
  SET status = 'suspended'
  WHERE school_id = p_school_id
    AND user_id = p_departing_user_id
    AND role = p_departing_role
    AND status = 'active';

  -- Record the departure.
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
    p_departing_user_id,
    NULL,
    p_departing_role,
    NULL,
    'deactivate_only',
    p_reason,
    'completed',
    v_actor,
    NOW()
  )
  RETURNING id INTO v_handover_id;

  RETURN v_handover_id;
END;
$$;

REVOKE ALL ON FUNCTION public.deactivate_school_staff(
  UUID, UUID, TEXT, TEXT
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.deactivate_school_staff(
  UUID, UUID, TEXT, TEXT
) FROM anon;

GRANT EXECUTE ON FUNCTION public.deactivate_school_staff(
  UUID, UUID, TEXT, TEXT
) TO authenticated;

-- ============================================
-- PERMANENT STAFF HANDOVER AUDIT HISTORY
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_staff_handover_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION
    'Staff handover history is permanent and cannot be edited or deleted. Create a new record to document a correction.';
END;
$$;

-- ============================================
-- SECURE STAFF HANDOVER HISTORY INSERTION
-- ============================================

-- Remove all direct client privileges, including TRUNCATE.
REVOKE ALL PRIVILEGES
ON TABLE public.staff_handovers
FROM anon, authenticated;

-- Allow authenticated school administrators to read history.
-- RLS policies still control which rows they can see.
GRANT SELECT
ON TABLE public.staff_handovers
TO authenticated;

DROP TRIGGER IF EXISTS
  protect_staff_handover_history
ON public.staff_handovers;

CREATE TRIGGER protect_staff_handover_history
BEFORE UPDATE OR DELETE
ON public.staff_handovers
FOR EACH ROW
EXECUTE FUNCTION public.prevent_staff_handover_changes();
