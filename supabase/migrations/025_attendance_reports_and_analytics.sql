
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 025:
-- ATTENDANCE REPORTS AND ANALYTICS
-- ============================================

BEGIN;

-- ============================================
-- 1. PERFORMANCE INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS
  idx_attendance_sessions_school_year_term
ON public.attendance_sessions (
  school_id,
  academic_year_id,
  term_id
);

CREATE INDEX IF NOT EXISTS
  idx_attendance_sessions_class_date
ON public.attendance_sessions (
  school_id,
  class_id,
  attendance_date
);

CREATE INDEX IF NOT EXISTS
  idx_attendance_records_student
ON public.attendance_records (
  school_id,
  student_id,
  session_id
);

CREATE INDEX IF NOT EXISTS
  idx_attendance_records_session_status
ON public.attendance_records (
  school_id,
  session_id,
  attendance_status
);


-- ============================================
-- 2. STUDENT ATTENDANCE SUMMARIES
-- Completed sessions only.
-- Excused sessions are excluded from the
-- attendance-rate denominator.
-- ============================================

CREATE OR REPLACE VIEW
  public.student_attendance_summaries
WITH (security_invoker = true)
AS

SELECT
  s.school_id,
  s.academic_year_id,
  s.term_id,
  s.class_id,
  st.id AS student_id,
  st.admission_number,
  st.first_name,
  st.last_name,

  COUNT(s.id) AS total_sessions,

  COUNT(ar.id) AS marked_sessions,

  COUNT(*) FILTER (
    WHERE ar.attendance_status = 'present'
  ) AS present_count,

  COUNT(*) FILTER (
    WHERE ar.attendance_status = 'absent'
  ) AS absent_count,

  COUNT(*) FILTER (
    WHERE ar.attendance_status = 'late'
  ) AS late_count,

  COUNT(*) FILTER (
    WHERE ar.attendance_status = 'excused'
  ) AS excused_count,

  COUNT(*) FILTER (
    WHERE ar.id IS NULL
  ) AS unmarked_count,

  ROUND(
    100.0 *
    COUNT(*) FILTER (
      WHERE ar.attendance_status IN ('present', 'late')
    )
    /
    NULLIF(
      COUNT(*) FILTER (
        WHERE ar.attendance_status IN (
          'present',
          'absent',
          'late'
        )
      ),
      0
    ),
    2
  ) AS attendance_percentage

FROM public.attendance_sessions s

JOIN public.students st
  ON st.school_id = s.school_id
 AND st.class_id = s.class_id
 AND (
   s.stream_id IS NULL
   OR st.stream_id = s.stream_id
 )

LEFT JOIN public.attendance_records ar
  ON ar.school_id = s.school_id
 AND ar.session_id = s.id
 AND ar.student_id = st.id

WHERE s.status = 'completed'

GROUP BY
  s.school_id,
  s.academic_year_id,
  s.term_id,
  s.class_id,
  st.id,
  st.admission_number,
  st.first_name,
  st.last_name;


-- ============================================
-- 3. CLASS AND STREAM SESSION SUMMARIES
-- Includes open and completed sessions.
-- ============================================

CREATE OR REPLACE VIEW
  public.attendance_session_class_summaries
WITH (security_invoker = true)
AS

SELECT
  s.id AS session_id,
  s.school_id,
  s.academic_year_id,
  s.term_id,
  s.class_id,
  s.stream_id,
  s.attendance_date,
  s.session_label,
  s.status AS session_status,

  COUNT(st.id) AS eligible_students,

  COUNT(ar.id) AS marked_students,

  COUNT(st.id) - COUNT(ar.id)
    AS unmarked_students,

  COUNT(ar.id) FILTER (
    WHERE ar.attendance_status = 'present'
  ) AS present_count,

  COUNT(ar.id) FILTER (
    WHERE ar.attendance_status = 'absent'
  ) AS absent_count,

  COUNT(ar.id) FILTER (
    WHERE ar.attendance_status = 'late'
  ) AS late_count,

  COUNT(ar.id) FILTER (
    WHERE ar.attendance_status = 'excused'
  ) AS excused_count,

  ROUND(
    100.0 *
    COUNT(ar.id) FILTER (
      WHERE ar.attendance_status IN ('present', 'late')
    )
    /
    NULLIF(
      COUNT(ar.id) FILTER (
        WHERE ar.attendance_status IN (
          'present',
          'absent',
          'late'
        )
      ),
      0
    ),
    2
  ) AS attendance_percentage

FROM public.attendance_sessions s

LEFT JOIN public.students st
  ON st.school_id = s.school_id
 AND st.class_id = s.class_id
 AND (
   s.stream_id IS NULL
   OR st.stream_id = s.stream_id
 )

LEFT JOIN public.attendance_records ar
  ON ar.school_id = s.school_id
 AND ar.session_id = s.id
 AND ar.student_id = st.id

GROUP BY
  s.id,
  s.school_id,
  s.academic_year_id,
  s.term_id,
  s.class_id,
  s.stream_id,
  s.attendance_date,
  s.session_label,
  s.status;


-- ============================================
-- 4. INDIVIDUAL ATTENDANCE HISTORY
-- ============================================

CREATE OR REPLACE VIEW
  public.student_attendance_history
WITH (security_invoker = true)
AS

SELECT
  ar.id AS attendance_record_id,
  ar.school_id,
  ar.student_id,
  st.admission_number,
  st.first_name,
  st.last_name,

  s.id AS session_id,
  s.academic_year_id,
  s.term_id,
  s.class_id,
  s.stream_id,
  s.attendance_date,
  s.session_label,
  s.status AS session_status,

  ar.attendance_status,
  ar.arrival_time,
  ar.comment,
  ar.marked_by,
  ar.created_at,
  ar.updated_at

FROM public.attendance_records ar

JOIN public.attendance_sessions s
  ON s.id = ar.session_id
 AND s.school_id = ar.school_id

JOIN public.students st
  ON st.id = ar.student_id
 AND st.school_id = ar.school_id;


-- ============================================
-- 5. ACCESS PERMISSIONS
-- Views use the underlying tables' RLS
-- through security_invoker.
-- ============================================

GRANT SELECT ON
  public.student_attendance_summaries,
  public.attendance_session_class_summaries,
  public.student_attendance_history
TO authenticated;


-- ============================================
-- 6. DOCUMENTATION
-- ============================================

COMMENT ON VIEW public.student_attendance_summaries IS
  'Student attendance totals and percentages for completed sessions.';

COMMENT ON VIEW public.attendance_session_class_summaries IS
  'Class and stream attendance summaries for individual sessions.';

COMMENT ON VIEW public.student_attendance_history IS
  'Individual student attendance record history.';

COMMIT;

-- ============================================
-- END MIGRATION 025
-- ============================================
