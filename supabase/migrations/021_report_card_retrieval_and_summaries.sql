
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 021
-- REPORT RETRIEVAL AND SUMMARIES
-- ============================================

BEGIN;

-- ============================================
-- 1. REPORT CARD RETRIEVAL VIEW
-- ============================================

CREATE OR REPLACE VIEW public.student_report_details
WITH (security_invoker = true)
AS
SELECT
    rc.id AS report_card_id,
    rc.school_id,
    rc.student_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id,
    rc.grading_profile_id,
    rc.report_title,
    rc.overall_score,
    rc.overall_average,
    rc.total_points,
    rc.aggregate,
    rc.division,
    rc.teacher_comment,
    rc.head_teacher_comment,
    rc.status,
    rc.generated_by,
    rc.reviewed_by,
    rc.reviewed_at,
    rc.published_by,
    rc.published_at,
    rc.created_at,
    rc.updated_at,

    s.admission_number,
    s.first_name,
    s.last_name,
    s.other_names,

    c.name AS class_name,
    ay.name AS academic_year,
    t.name AS term_name

FROM public.report_cards rc

JOIN public.students s
  ON s.id = rc.student_id
 AND s.school_id = rc.school_id

JOIN public.classes c
  ON c.id = rc.class_id
 AND c.school_id = rc.school_id

JOIN public.academic_years ay
  ON ay.id = rc.academic_year_id
 AND ay.school_id = rc.school_id

JOIN public.academic_terms t
  ON t.id = rc.term_id
 AND t.school_id = rc.school_id;

-- ============================================
-- 2. REPORT SUBJECT DETAILS VIEW
-- ============================================

CREATE OR REPLACE VIEW public.report_subject_details
WITH (security_invoker = true)
AS
SELECT
    rcs.id,
    rcs.school_id,
    rcs.report_card_id,
    rcs.subject_name,
    rcs.subject_code,
    rcs.score,
    rcs.max_score,
    rcs.grade_label,
    rcs.points,
    rcs.aggregate_points,
    rcs.result_status,
    rcs.teacher_comment,
    rcs.sort_order,
    rc.student_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id,
    rc.status AS report_status

FROM public.report_card_subjects rcs

JOIN public.report_cards rc
  ON rc.id = rcs.report_card_id
 AND rc.school_id = rcs.school_id;

-- ============================================
-- 3. CLASS REPORT SUMMARY VIEW
-- ============================================

CREATE OR REPLACE VIEW public.class_report_summaries
WITH (security_invoker = true)
AS
SELECT
    rc.school_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id,

    COUNT(*) AS total_reports,

    COUNT(*) FILTER (
        WHERE rc.status = 'draft'
    ) AS draft_reports,

    COUNT(*) FILTER (
        WHERE rc.status = 'reviewed'
    ) AS reviewed_reports,

    COUNT(*) FILTER (
        WHERE rc.status = 'published'
    ) AS published_reports,

    ROUND(
        AVG(rc.overall_average),
        2
    ) AS class_average

FROM public.report_cards rc

GROUP BY
    rc.school_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id;

-- ============================================
-- 4. SUBJECT PERFORMANCE SUMMARY VIEW
-- ============================================

CREATE OR REPLACE VIEW public.subject_performance_summaries
WITH (security_invoker = true)
AS
SELECT
    rcs.school_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id,
    rcs.subject_name,

    COUNT(*) AS total_students,

    COUNT(*) FILTER (
        WHERE rcs.result_status = 'available'
    ) AS students_with_results,

    COUNT(*) FILTER (
        WHERE rcs.result_status = 'absent'
    ) AS absent_students,

    COUNT(*) FILTER (
        WHERE rcs.result_status = 'exempt'
    ) AS exempt_students,

    ROUND(
        AVG(
            CASE
                WHEN rcs.result_status = 'available'
                     AND rcs.max_score > 0
                THEN (rcs.score / rcs.max_score) * 100
                ELSE NULL
            END
        ),
        2
    ) AS average_percentage

FROM public.report_card_subjects rcs

JOIN public.report_cards rc
  ON rc.id = rcs.report_card_id
 AND rc.school_id = rcs.school_id

WHERE rc.status = 'published'

GROUP BY
    rcs.school_id,
    rc.class_id,
    rc.academic_year_id,
    rc.term_id,
    rcs.subject_name;

-- ============================================
-- 5. INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS idx_report_cards_class_term
ON public.report_cards (
    school_id,
    class_id,
    academic_year_id,
    term_id
);

CREATE INDEX IF NOT EXISTS idx_report_cards_status
ON public.report_cards (
    school_id,
    status
);

CREATE INDEX IF NOT EXISTS idx_report_subjects_status
ON public.report_card_subjects (
    school_id,
    report_card_id
);

-- ============================================
-- 6. VIEW PERMISSIONS
-- ============================================

GRANT SELECT ON public.student_report_details
TO authenticated;

GRANT SELECT ON public.report_subject_details
TO authenticated;

GRANT SELECT ON public.class_report_summaries
TO authenticated;

GRANT SELECT ON public.subject_performance_summaries
TO authenticated;

COMMIT;
