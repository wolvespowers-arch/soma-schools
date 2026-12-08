
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 019: REPORT CARDS AND PERFORMANCE
-- ============================================

BEGIN;

-- ============================================
-- 1. INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS idx_report_cards_school_term
ON public.report_cards (school_id, academic_year_id, term_id);

CREATE INDEX IF NOT EXISTS idx_report_cards_student
ON public.report_cards (school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_report_card_subjects_report
ON public.report_card_subjects (school_id, report_card_id);

-- ============================================
-- 2. REPORT CARD GENERATION
-- ============================================

CREATE OR REPLACE FUNCTION public.generate_student_report_card(
    p_school_id UUID,
    p_student_id UUID,
    p_academic_year_id UUID,
    p_term_id UUID,
    p_grading_profile_id UUID,
    p_report_title TEXT DEFAULT 'Student Report'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_class_id UUID;
    v_report_id UUID;
    v_profile RECORD;
    v_existing_status TEXT;
    v_overall_score NUMERIC;
    v_overall_average NUMERIC;
    v_total_points NUMERIC;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'You must be signed in.';
    END IF;

    -- Only school owners, administrators and headteachers
    -- may generate complete student report cards.
    IF NOT EXISTS (
        SELECT 1
        FROM public.school_memberships m
        WHERE m.school_id = p_school_id
          AND m.user_id = v_actor
          AND m.status = 'active'
          AND m.role IN ('owner', 'school_admin', 'head_teacher')
    ) THEN
        RAISE EXCEPTION 'You do not have permission to generate report cards.';
    END IF;

    -- Verify student and obtain current class.
    SELECT s.class_id
    INTO v_class_id
    FROM public.students s
    WHERE s.id = p_student_id
      AND s.school_id = p_school_id;

    IF v_class_id IS NULL THEN
        RAISE EXCEPTION 'Student not found in this school.';
    END IF;

    -- Verify academic year and term.
    IF NOT EXISTS (
        SELECT 1
        FROM public.academic_terms t
        WHERE t.id = p_term_id
          AND t.school_id = p_school_id
          AND t.academic_year_id = p_academic_year_id
    ) THEN
        RAISE EXCEPTION 'The selected term does not belong to the selected academic year.';
    END IF;

    -- Verify grading profile.
    SELECT gp.*
    INTO v_profile
    FROM public.grading_profiles gp
    WHERE gp.id = p_grading_profile_id
      AND gp.school_id = p_school_id
      AND gp.status = 'active';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'An active grading profile is required.';
    END IF;

    IF p_report_title IS NULL OR length(trim(p_report_title)) = 0 THEN
        RAISE EXCEPTION 'Report title cannot be empty.';
    END IF;

    -- Lock an existing report card, if one exists.
    SELECT rc.id, rc.status
    INTO v_report_id, v_existing_status
    FROM public.report_cards rc
    WHERE rc.school_id = p_school_id
      AND rc.student_id = p_student_id
      AND rc.academic_year_id = p_academic_year_id
      AND rc.term_id = p_term_id
    FOR UPDATE;

    IF v_report_id IS NOT NULL
       AND v_existing_status <> 'draft' THEN
        RAISE EXCEPTION
          'This report card is already reviewed or published. Create a revision through the report revision workflow.';
    END IF;

    -- Create or update the draft report card.
    IF v_report_id IS NULL THEN
        INSERT INTO public.report_cards (
            school_id,
            student_id,
            class_id,
            academic_year_id,
            term_id,
            grading_profile_id,
            report_title,
            status,
            generated_by
        )
        VALUES (
            p_school_id,
            p_student_id,
            v_class_id,
            p_academic_year_id,
            p_term_id,
            p_grading_profile_id,
            trim(p_report_title),
            'draft',
            v_actor
        )
        RETURNING id INTO v_report_id;
    ELSE
        UPDATE public.report_cards
        SET grading_profile_id = p_grading_profile_id,
            report_title = trim(p_report_title),
            class_id = v_class_id,
            generated_by = v_actor,
            updated_at = now()
        WHERE id = v_report_id
          AND school_id = p_school_id;

        -- Replace only the subjects belonging to this draft.
        DELETE FROM public.report_card_subjects
        WHERE report_card_id = v_report_id
          AND school_id = p_school_id;
    END IF;

    -- ========================================
    -- 3. CALCULATE SUBJECT PERFORMANCE
    -- ========================================

    WITH subject_totals AS (
        SELECT
            sub.id AS subject_id,
            sub.name AS subject_name,
            sub.code AS subject_code,

            SUM(ass.max_score) AS total_max_score,

            SUM(am.score) FILTER (
                WHERE am.mark_status = 'marked'
            ) AS total_score,

            COUNT(am.id) AS total_entries,

            COUNT(am.id) FILTER (
                WHERE am.mark_status = 'marked'
            ) AS marked_entries,

            COUNT(am.id) FILTER (
                WHERE am.mark_status = 'absent'
            ) AS absent_entries,

            COUNT(am.id) FILTER (
                WHERE am.mark_status = 'exempt'
            ) AS exempt_entries

        FROM public.assessments a

        JOIN public.assessment_subjects ass
          ON ass.assessment_id = a.id
         AND ass.school_id = a.school_id

        JOIN public.class_subjects cs
          ON cs.id = ass.class_subject_id
         AND cs.school_id = a.school_id

        JOIN public.subjects sub
          ON sub.id = cs.subject_id
         AND sub.school_id = a.school_id

        JOIN public.assessment_marks am
          ON am.assessment_subject_id = ass.id
         AND am.school_id = a.school_id
         AND am.student_id = p_student_id

        WHERE a.school_id = p_school_id
          AND a.academic_year_id = p_academic_year_id
          AND a.term_id = p_term_id
          AND a.class_id = v_class_id
          AND a.status = 'published'
          AND (
              a.stream_id IS NULL
              OR a.stream_id = (
                  SELECT s.stream_id
                  FROM public.students s
                  WHERE s.id = p_student_id
                    AND s.school_id = p_school_id
              )
          )

        GROUP BY sub.id, sub.name, sub.code
    ),
    graded_subjects AS (
        SELECT
            st.*,

            CASE
                WHEN v_profile.assessment_model = 'developmental'
                    THEN 'developmental'
                WHEN st.marked_entries > 0
                    THEN 'available'
                WHEN st.total_entries > 0
                     AND st.absent_entries = st.total_entries
                    THEN 'absent'
                WHEN st.total_entries > 0
                     AND st.exempt_entries = st.total_entries
                    THEN 'exempt'
                ELSE 'missing'
            END AS result_status,

            CASE
                WHEN st.marked_entries > 0
                     AND st.total_max_score > 0
                THEN
                    (st.total_score / st.total_max_score)
                    * v_profile.max_score
                ELSE NULL
            END AS normalized_score

        FROM subject_totals st
    ),
    final_subjects AS (
        SELECT
            gs.*,
            gb.grade_label,
            gb.points,
            gb.aggregate_points

        FROM graded_subjects gs

        LEFT JOIN public.grade_bands gb
          ON gb.grading_profile_id = p_grading_profile_id
         AND gs.normalized_score >= gb.min_score
         AND gs.normalized_score <= gb.max_score
    )

    INSERT INTO public.report_card_subjects (
        school_id,
        report_card_id,
        subject_name,
        subject_code,
        score,
        max_score,
        grade_label,
        points,
        aggregate_points,
        result_status,
        sort_order
    )
    SELECT
        p_school_id,
        v_report_id,
        fs.subject_name,
        fs.subject_code,
        fs.total_score,
        fs.total_max_score,
        fs.grade_label,
        fs.points,
        fs.aggregate_points,
        fs.result_status,
        ROW_NUMBER() OVER (
            ORDER BY fs.subject_name
        )
    FROM final_subjects fs;

    -- ========================================
    -- 4. CALCULATE OVERALL PERFORMANCE
    -- ========================================

    SELECT
        SUM(rcs.score),
        AVG(
            CASE
                WHEN rcs.score IS NOT NULL
                     AND rcs.max_score > 0
                THEN (rcs.score / rcs.max_score) * 100
                ELSE NULL
            END
        ),
        SUM(rcs.points)

    INTO
        v_overall_score,
        v_overall_average,
        v_total_points

    FROM public.report_card_subjects rcs
    WHERE rcs.report_card_id = v_report_id
      AND rcs.school_id = p_school_id;

    UPDATE public.report_cards
    SET overall_score = v_overall_score,
        overall_average = v_overall_average,
        total_points = v_total_points,
        updated_at = now()
    WHERE id = v_report_id
      AND school_id = p_school_id;

    RETURN v_report_id;
END;
$$;

-- ============================================
-- 5. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.generate_student_report_card(
    UUID, UUID, UUID, UUID, UUID, TEXT
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.generate_student_report_card(
    UUID, UUID, UUID, UUID, UUID, TEXT
)
TO authenticated;

COMMENT ON FUNCTION public.generate_student_report_card(
    UUID, UUID, UUID, UUID, UUID, TEXT
)
IS 'Generates or refreshes a draft student report card from published assessments and the selected grading profile.';

COMMIT;
