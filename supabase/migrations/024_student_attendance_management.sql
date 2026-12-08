
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 024
-- STUDENT ATTENDANCE MANAGEMENT
-- ============================================

BEGIN;

-- ============================================
-- 1. ATTENDANCE SESSIONS
-- ============================================

CREATE TABLE public.attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL,
    term_id UUID NOT NULL,
    class_id UUID NOT NULL,
    stream_id UUID,

    attendance_date DATE NOT NULL,

    session_label TEXT NOT NULL DEFAULT 'Daily Attendance',

    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'completed')),

    created_by UUID
        REFERENCES auth.users(id) ON DELETE SET NULL,

    completed_by UUID
        REFERENCES auth.users(id) ON DELETE SET NULL,

    completed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_sessions_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT attendance_sessions_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_sessions_term_fk
        FOREIGN KEY (term_id, school_id)
        REFERENCES public.academic_terms(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_sessions_class_fk
        FOREIGN KEY (class_id, school_id)
        REFERENCES public.classes(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_sessions_stream_fk
        FOREIGN KEY (stream_id, class_id, school_id)
        REFERENCES public.streams(id, class_id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_sessions_label_check
        CHECK (
            length(trim(session_label)) BETWEEN 1 AND 120
        )
);

CREATE UNIQUE INDEX attendance_sessions_unique_daily_scope
ON public.attendance_sessions (
    school_id,
    class_id,
    COALESCE(stream_id, '00000000-0000-0000-0000-000000000000'::uuid),
    attendance_date,
    session_label
);

CREATE INDEX idx_attendance_sessions_school_date
ON public.attendance_sessions (
    school_id,
    attendance_date DESC
);

CREATE INDEX idx_attendance_sessions_class_date
ON public.attendance_sessions (
    school_id,
    class_id,
    attendance_date DESC
);

-- ============================================
-- 2. ATTENDANCE RECORDS
-- ============================================

CREATE TABLE public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL,

    session_id UUID NOT NULL,

    student_id UUID NOT NULL,

    attendance_status TEXT NOT NULL DEFAULT 'present'
        CHECK (
            attendance_status IN (
                'present',
                'absent',
                'late',
                'excused'
            )
        ),

    arrival_time TIME,

    comment TEXT,

    marked_by UUID
        REFERENCES auth.users(id) ON DELETE SET NULL,

    marked_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT attendance_records_session_fk
        FOREIGN KEY (session_id, school_id)
        REFERENCES public.attendance_sessions(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_records_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT attendance_records_unique_student
        UNIQUE (school_id, session_id, student_id)
);

CREATE INDEX idx_attendance_records_student
ON public.attendance_records (
    school_id,
    student_id,
    marked_at DESC
);

CREATE INDEX idx_attendance_records_session
ON public.attendance_records (
    school_id,
    session_id
);

CREATE INDEX idx_attendance_records_status
ON public.attendance_records (
    school_id,
    attendance_status
);

-- ============================================
-- 3. VERIFY STUDENT SESSION PLACEMENT
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_attendance_record()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_class_id UUID;
    v_stream_id UUID;
    v_session_status TEXT;
    v_student_class UUID;
    v_student_stream UUID;
BEGIN
    SELECT
        s.class_id,
        s.stream_id,
        s.status
    INTO
        v_class_id,
        v_stream_id,
        v_session_status
    FROM public.attendance_sessions s
    WHERE s.id = NEW.session_id
      AND s.school_id = NEW.school_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Attendance session not found.';
    END IF;

    IF v_session_status <> 'open' THEN
        RAISE EXCEPTION 'This attendance session is completed.';
    END IF;

    SELECT
        st.class_id,
        st.stream_id
    INTO
        v_student_class,
        v_student_stream
    FROM public.students st
    WHERE st.id = NEW.student_id
      AND st.school_id = NEW.school_id
      AND st.status = 'active';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Active student not found.';
    END IF;

    IF v_student_class <> v_class_id THEN
        RAISE EXCEPTION
            'Student does not belong to the attendance class.';
    END IF;

    IF v_stream_id IS NOT NULL
       AND v_student_stream IS DISTINCT FROM v_stream_id THEN
        RAISE EXCEPTION
            'Student does not belong to the attendance stream.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER validate_attendance_record_trigger
BEFORE INSERT OR UPDATE ON public.attendance_records
FOR EACH ROW
EXECUTE FUNCTION public.validate_attendance_record();

-- ============================================
-- 4. PROTECT COMPLETED SESSIONS
-- ============================================

CREATE OR REPLACE FUNCTION public.protect_completed_attendance()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_session_status TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Attendance history cannot be permanently deleted.';
    END IF;

    SELECT s.status
    INTO v_session_status
    FROM public.attendance_sessions s
    WHERE s.id = OLD.session_id
      AND s.school_id = OLD.school_id
    FOR UPDATE;

    IF v_session_status = 'completed' THEN
        RAISE EXCEPTION
            'Completed attendance records cannot be directly changed.';
    END IF;

    IF NEW.session_id <> OLD.session_id
       OR NEW.student_id <> OLD.student_id
       OR NEW.school_id <> OLD.school_id THEN
        RAISE EXCEPTION
            'Attendance record identity cannot be changed.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_completed_attendance_trigger
BEFORE UPDATE OR DELETE ON public.attendance_records
FOR EACH ROW
EXECUTE FUNCTION public.protect_completed_attendance();

-- ============================================
-- 5. PROTECT SESSION IDENTITY
-- ============================================

CREATE OR REPLACE FUNCTION public.protect_attendance_session()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Attendance sessions cannot be permanently deleted.';
    END IF;

    IF OLD.status = 'completed' THEN
        RAISE EXCEPTION
            'Completed attendance sessions cannot be directly changed.';
    END IF;

    IF NEW.school_id <> OLD.school_id
       OR NEW.class_id <> OLD.class_id
       OR NEW.stream_id IS DISTINCT FROM OLD.stream_id
       OR NEW.academic_year_id <> OLD.academic_year_id
       OR NEW.term_id <> OLD.term_id
       OR NEW.attendance_date <> OLD.attendance_date THEN
        RAISE EXCEPTION
            'Attendance session identity cannot be changed.';
    END IF;

    IF NEW.status NOT IN ('open', 'completed') THEN
        RAISE EXCEPTION 'Invalid attendance session status.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_attendance_session_trigger
BEFORE UPDATE OR DELETE ON public.attendance_sessions
FOR EACH ROW
EXECUTE FUNCTION public.protect_attendance_session();

-- ============================================
-- 6. ATTENDANCE PERMISSION HELPER
-- ============================================

CREATE OR REPLACE FUNCTION private.can_manage_class_attendance(
    p_school_id UUID,
    p_class_id UUID,
    p_academic_year_id UUID,
    p_stream_id UUID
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
        WHERE m.school_id = p_school_id
          AND m.user_id = (SELECT auth.uid())
          AND m.status = 'active'
          AND m.role IN ('owner', 'school_admin', 'head_teacher')
    )
    OR EXISTS (
        SELECT 1
        FROM public.school_memberships m
        JOIN public.teachers t
          ON t.school_id = m.school_id
         AND t.user_id = m.user_id
         AND t.status = 'active'
        JOIN public.teaching_assignments ta
          ON ta.school_id = t.school_id
         AND ta.teacher_id = t.id
         AND ta.academic_year_id = p_academic_year_id
         AND ta.status = 'active'
        JOIN public.class_subjects cs
          ON cs.id = ta.class_subject_id
         AND cs.school_id = ta.school_id
         AND cs.class_id = p_class_id
         AND cs.status = 'active'
        WHERE m.school_id = p_school_id
          AND m.user_id = (SELECT auth.uid())
          AND m.status = 'active'
          AND m.role = 'teacher'
          AND (
              ta.stream_id IS NULL
              OR ta.stream_id = p_stream_id
          )
    );
$$;

-- ============================================
-- 7. CREATE ATTENDANCE SESSION
-- ============================================

CREATE OR REPLACE FUNCTION public.create_attendance_session(
    p_school_id UUID,
    p_academic_year_id UUID,
    p_term_id UUID,
    p_class_id UUID,
    p_stream_id UUID,
    p_attendance_date DATE,
    p_session_label TEXT DEFAULT 'Daily Attendance'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_session_id UUID;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT private.can_manage_class_attendance(
        p_school_id,
        p_class_id,
        p_academic_year_id,
        p_stream_id
    ) THEN
        RAISE EXCEPTION
            'You are not authorized to manage attendance for this class.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.academic_terms t
        WHERE t.id = p_term_id
          AND t.school_id = p_school_id
          AND t.academic_year_id = p_academic_year_id
          AND t.status <> 'completed'
    ) THEN
        RAISE EXCEPTION
            'The selected term is invalid or completed.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.classes c
        WHERE c.id = p_class_id
          AND c.school_id = p_school_id
          AND c.academic_year_id = p_academic_year_id
          AND c.status = 'active'
    ) THEN
        RAISE EXCEPTION 'Active class not found.';
    END IF;

    IF p_stream_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.streams s
           WHERE s.id = p_stream_id
             AND s.class_id = p_class_id
             AND s.school_id = p_school_id
             AND s.status = 'active'
       ) THEN
        RAISE EXCEPTION 'The selected stream is invalid.';
    END IF;

    IF p_attendance_date IS NULL
       OR p_attendance_date > CURRENT_DATE THEN
        RAISE EXCEPTION
            'Attendance date cannot be in the future.';
    END IF;

    INSERT INTO public.attendance_sessions (
        school_id,
        academic_year_id,
        term_id,
        class_id,
        stream_id,
        attendance_date,
        session_label,
        created_by
    )
    VALUES (
        p_school_id,
        p_academic_year_id,
        p_term_id,
        p_class_id,
        p_stream_id,
        p_attendance_date,
        COALESCE(
            NULLIF(trim(p_session_label), ''),
            'Daily Attendance'
        ),
        v_actor
    )
    RETURNING id INTO v_session_id;

    RETURN v_session_id;
END;
$$;

-- ============================================
-- 8. MARK STUDENT ATTENDANCE
-- ============================================

CREATE OR REPLACE FUNCTION public.mark_student_attendance(
    p_school_id UUID,
    p_session_id UUID,
    p_student_id UUID,
    p_attendance_status TEXT,
    p_arrival_time TIME DEFAULT NULL,
    p_comment TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_class_id UUID;
    v_year_id UUID;
    v_stream_id UUID;
    v_record_id UUID;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF p_attendance_status NOT IN (
        'present', 'absent', 'late', 'excused'
    ) THEN
        RAISE EXCEPTION 'Invalid attendance status.';
    END IF;

    IF length(COALESCE(p_comment, '')) > 500 THEN
        RAISE EXCEPTION 'Attendance comment is too long.';
    END IF;

    SELECT
        s.class_id,
        s.academic_year_id,
        s.stream_id
    INTO
        v_class_id,
        v_year_id,
        v_stream_id
    FROM public.attendance_sessions s
    WHERE s.id = p_session_id
      AND s.school_id = p_school_id
      AND s.status = 'open'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Open attendance session not found.';
    END IF;

    IF NOT private.can_manage_class_attendance(
        p_school_id,
        v_class_id,
        v_year_id,
        v_stream_id
    ) THEN
        RAISE EXCEPTION 'You cannot mark attendance for this session.';
    END IF;

    INSERT INTO public.attendance_records (
        school_id,
        session_id,
        student_id,
        attendance_status,
        arrival_time,
        comment,
        marked_by,
        marked_at,
        updated_at
    )
    VALUES (
        p_school_id,
        p_session_id,
        p_student_id,
        p_attendance_status,
        p_arrival_time,
        p_comment,
        v_actor,
        now(),
        now()
    )
    ON CONFLICT (school_id, session_id, student_id)
    DO UPDATE SET
        attendance_status = EXCLUDED.attendance_status,
        arrival_time = EXCLUDED.arrival_time,
        comment = EXCLUDED.comment,
        marked_by = EXCLUDED.marked_by,
        marked_at = now(),
        updated_at = now()
    RETURNING id INTO v_record_id;

    RETURN v_record_id;
END;
$$;

-- ============================================
-- 9. COMPLETE ATTENDANCE SESSION
-- ============================================

CREATE OR REPLACE FUNCTION public.complete_attendance_session(
    p_school_id UUID,
    p_session_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_class_id UUID;
    v_year_id UUID;
    v_stream_id UUID;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    SELECT
        s.class_id,
        s.academic_year_id,
        s.stream_id
    INTO
        v_class_id,
        v_year_id,
        v_stream_id
    FROM public.attendance_sessions s
    WHERE s.id = p_session_id
      AND s.school_id = p_school_id
      AND s.status = 'open'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Open attendance session not found.';
    END IF;

    IF NOT private.can_manage_class_attendance(
        p_school_id,
        v_class_id,
        v_year_id,
        v_stream_id
    ) THEN
        RAISE EXCEPTION 'You cannot complete this attendance session.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.attendance_records ar
        WHERE ar.school_id = p_school_id
          AND ar.session_id = p_session_id
    ) THEN
        RAISE EXCEPTION
            'Mark at least one student before completing attendance.';
    END IF;

    UPDATE public.attendance_sessions
    SET status = 'completed',
        completed_by = v_actor,
        completed_at = now(),
        updated_at = now()
    WHERE id = p_session_id
      AND school_id = p_school_id;

    RETURN true;
END;
$$;

-- ============================================
-- 10. ATTENDANCE SUMMARY VIEW
-- ============================================

CREATE OR REPLACE VIEW public.attendance_session_summaries
WITH (security_invoker = true)
AS
SELECT
    s.id AS session_id,
    s.school_id,
    s.class_id,
    s.stream_id,
    s.academic_year_id,
    s.term_id,
    s.attendance_date,
    s.session_label,
    s.status,

    COUNT(ar.id) AS marked_students,

    COUNT(ar.id) FILTER (
        WHERE ar.attendance_status = 'present'
    ) AS present_students,

    COUNT(ar.id) FILTER (
        WHERE ar.attendance_status = 'absent'
    ) AS absent_students,

    COUNT(ar.id) FILTER (
        WHERE ar.attendance_status = 'late'
    ) AS late_students,

    COUNT(ar.id) FILTER (
        WHERE ar.attendance_status = 'excused'
    ) AS excused_students

FROM public.attendance_sessions s

LEFT JOIN public.attendance_records ar
  ON ar.session_id = s.id
 AND ar.school_id = s.school_id

GROUP BY
    s.id,
    s.school_id,
    s.class_id,
    s.stream_id,
    s.academic_year_id,
    s.term_id,
    s.attendance_date,
    s.session_label,
    s.status;

GRANT SELECT ON public.attendance_session_summaries
TO authenticated;

-- ============================================
-- 11. ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.attendance_sessions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.attendance_records
ENABLE ROW LEVEL SECURITY;

CREATE POLICY attendance_sessions_member_select
ON public.attendance_sessions
FOR SELECT
TO authenticated
USING (
    private.is_school_member(school_id)
);

CREATE POLICY attendance_records_member_select
ON public.attendance_records
FOR SELECT
TO authenticated
USING (
    private.is_school_member(school_id)
);

REVOKE ALL PRIVILEGES
ON public.attendance_sessions,
   public.attendance_records
FROM PUBLIC, anon, authenticated;

GRANT SELECT
ON public.attendance_sessions,
   public.attendance_records
TO authenticated;

-- ============================================
-- 12. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.validate_attendance_record()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.protect_completed_attendance()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.protect_attendance_session()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
private.can_manage_class_attendance(UUID, UUID, UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
private.can_manage_class_attendance(UUID, UUID, UUID, UUID)
TO authenticated;

REVOKE ALL ON FUNCTION
public.create_attendance_session(UUID, UUID, UUID, UUID, UUID, DATE, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.create_attendance_session(UUID, UUID, UUID, UUID, UUID, DATE, TEXT)
TO authenticated;

REVOKE ALL ON FUNCTION
public.mark_student_attendance(UUID, UUID, UUID, TEXT, TIME, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.mark_student_attendance(UUID, UUID, UUID, TEXT, TIME, TEXT)
TO authenticated;

REVOKE ALL ON FUNCTION
public.complete_attendance_session(UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.complete_attendance_session(UUID, UUID)
TO authenticated;

COMMENT ON TABLE public.attendance_sessions
IS 'Daily or scheduled attendance registers for school classes and streams.';

COMMENT ON TABLE public.attendance_records
IS 'Individual student attendance records.';

COMMIT;
