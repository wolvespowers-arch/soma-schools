
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 018: MARKS ENTRY AND CALCULATIONS
-- ============================================

BEGIN;

-- ============================================
-- 1. PERFORMANCE INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS idx_assessment_marks_student
ON public.assessment_marks (school_id, student_id);

CREATE INDEX IF NOT EXISTS idx_assessment_marks_subject
ON public.assessment_marks (school_id, assessment_subject_id);

CREATE INDEX IF NOT EXISTS idx_assessment_subjects_assessment
ON public.assessment_subjects (school_id, assessment_id);

CREATE INDEX IF NOT EXISTS idx_students_class_stream
ON public.students (school_id, class_id, stream_id);


-- ============================================
-- 2. PROTECT MARKS FROM UNAUTHORIZED CHANGES
-- ============================================

CREATE OR REPLACE FUNCTION public.protect_assessment_mark_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_assessment_status text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION
      'Assessment marks cannot be permanently deleted. Use an authorized correction process.';
  END IF;

  SELECT a.status
  INTO v_assessment_status
  FROM public.assessment_subjects s
  JOIN public.assessments a
    ON a.id = s.assessment_id
   AND a.school_id = s.school_id
  WHERE s.id = NEW.assessment_subject_id
    AND s.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assessment subject was not found.';
  END IF;

  IF v_assessment_status <> 'draft' THEN
    RAISE EXCEPTION
      'Marks can only be changed while the assessment is in draft status.';
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.school_id IS DISTINCT FROM OLD.school_id
       OR NEW.assessment_subject_id IS DISTINCT FROM OLD.assessment_subject_id
       OR NEW.student_id IS DISTINCT FROM OLD.student_id THEN
      RAISE EXCEPTION
        'The identity of an existing assessment mark cannot be changed.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_assessment_mark_changes
ON public.assessment_marks;

CREATE TRIGGER protect_assessment_mark_changes
BEFORE INSERT OR UPDATE OR DELETE
ON public.assessment_marks
FOR EACH ROW
EXECUTE FUNCTION public.protect_assessment_mark_changes();


-- ============================================
-- 3. VALIDATE MARKS BEFORE SAVING
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_assessment_mark()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_class_id uuid;
  v_stream_id uuid;
  v_max_score numeric;
  v_student_class_id uuid;
  v_student_stream_id uuid;
  v_student_status text;
BEGIN
  SELECT
    a.class_id,
    a.stream_id,
    s.max_score
  INTO
    v_class_id,
    v_stream_id,
    v_max_score
  FROM public.assessment_subjects s
  JOIN public.assessments a
    ON a.id = s.assessment_id
   AND a.school_id = s.school_id
  WHERE s.id = NEW.assessment_subject_id
    AND s.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid assessment subject.';
  END IF;

  SELECT
    st.class_id,
    st.stream_id,
    st.status
  INTO
    v_student_class_id,
    v_student_stream_id,
    v_student_status
  FROM public.students st
  WHERE st.id = NEW.student_id
    AND st.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Student does not belong to this school.';
  END IF;

  IF v_student_class_id <> v_class_id THEN
    RAISE EXCEPTION
      'Student does not belong to the assessment class.';
  END IF;

  IF v_stream_id IS NOT NULL
     AND v_student_stream_id IS DISTINCT FROM v_stream_id THEN
    RAISE EXCEPTION
      'Student does not belong to the assessment stream.';
  END IF;

  IF v_student_status <> 'active' THEN
    RAISE EXCEPTION
      'Only active students can receive new assessment marks.';
  END IF;

  IF NEW.mark_status NOT IN ('marked', 'absent', 'exempt', 'missing') THEN
    RAISE EXCEPTION 'Invalid mark status.';
  END IF;

  IF NEW.mark_status = 'marked' THEN
    IF NEW.score IS NULL OR NEW.score < 0 THEN
      RAISE EXCEPTION
        'A marked result requires a score of zero or greater.';
    END IF;

    IF NEW.score > v_max_score THEN
      RAISE EXCEPTION
        'Score cannot exceed the subject maximum of %.',
        v_max_score;
    END IF;
  ELSE
    IF NEW.score IS NOT NULL THEN
      RAISE EXCEPTION
        'Absent, exempt and missing results must not contain a score.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS validate_assessment_mark
ON public.assessment_marks;

CREATE TRIGGER validate_assessment_mark
BEFORE INSERT OR UPDATE
ON public.assessment_marks
FOR EACH ROW
EXECUTE FUNCTION public.validate_assessment_mark();


-- ============================================
-- 4. SECURE MARK ENTRY FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION public.enter_assessment_mark(
  p_assessment_subject_id uuid,
  p_student_id uuid,
  p_score numeric DEFAULT NULL,
  p_mark_status text DEFAULT 'marked',
  p_teacher_comment text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid;
  v_school_id uuid;
  v_assessment_id uuid;
  v_class_id uuid;
  v_academic_year_id uuid;
  v_stream_id uuid;
  v_class_subject_id uuid;
  v_assessment_status text;
  v_role text;
  v_is_admin boolean;
  v_teacher_id uuid;
  v_mark_id uuid;
BEGIN
  v_user_id := (SELECT auth.uid());

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'You must be signed in.';
  END IF;

  IF p_mark_status NOT IN ('marked', 'absent', 'exempt', 'missing') THEN
    RAISE EXCEPTION 'Invalid mark status.';
  END IF;

  SELECT
    s.school_id,
    s.assessment_id,
    s.class_subject_id,
    a.class_id,
    a.academic_year_id,
    a.stream_id,
    a.status
  INTO
    v_school_id,
    v_assessment_id,
    v_class_subject_id,
    v_class_id,
    v_academic_year_id,
    v_stream_id,
    v_assessment_status
  FROM public.assessment_subjects s
  JOIN public.assessments a
    ON a.id = s.assessment_id
   AND a.school_id = s.school_id
  WHERE s.id = p_assessment_subject_id
  FOR UPDATE OF a;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assessment subject not found.';
  END IF;

  IF v_assessment_status <> 'draft' THEN
    RAISE EXCEPTION
      'Marks can only be entered into draft assessments.';
  END IF;

  SELECT m.role
  INTO v_role
  FROM public.school_memberships m
  WHERE m.school_id = v_school_id
    AND m.user_id = v_user_id
    AND m.status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have active membership in this school.';
  END IF;

  v_is_admin := private.is_school_admin(v_school_id);

  IF NOT v_is_admin THEN
    SELECT t.id
    INTO v_teacher_id
    FROM public.teachers t
    WHERE t.school_id = v_school_id
      AND t.user_id = v_user_id
      AND t.status = 'active';

    IF v_teacher_id IS NULL THEN
      RAISE EXCEPTION 'No active teacher record is linked to your account.';
    END IF;

    IF v_role NOT IN ('teacher', 'head_teacher') THEN
      RAISE EXCEPTION 'Your school role cannot enter assessment marks.';
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM public.teaching_assignments ta
      WHERE ta.school_id = v_school_id
        AND ta.teacher_id = v_teacher_id
        AND ta.class_subject_id = v_class_subject_id
        AND ta.academic_year_id = v_academic_year_id
        AND ta.status = 'active'
        AND (
          (v_stream_id IS NULL AND ta.stream_id IS NULL)
          OR
          (v_stream_id IS NOT NULL
            AND (ta.stream_id IS NULL OR ta.stream_id = v_stream_id))
        )
    ) THEN
      RAISE EXCEPTION
        'You are not assigned to teach this subject for this class and stream.';
    END IF;
  END IF;

  INSERT INTO public.assessment_marks (
    school_id,
    assessment_subject_id,
    student_id,
    score,
    mark_status,
    teacher_comment,
    entered_by,
    entered_at,
    updated_at
  )
  VALUES (
    v_school_id,
    p_assessment_subject_id,
    p_student_id,
    p_score,
    p_mark_status,
    p_teacher_comment,
    v_user_id,
    now(),
    now()
  )
  ON CONFLICT (school_id, assessment_subject_id, student_id)
  DO UPDATE SET
    score = EXCLUDED.score,
    mark_status = EXCLUDED.mark_status,
    teacher_comment = EXCLUDED.teacher_comment,
    entered_by = EXCLUDED.entered_by,
    entered_at = EXCLUDED.entered_at,
    updated_at = now()
  RETURNING id INTO v_mark_id;

  RETURN v_mark_id;
END;
$$;


-- ============================================
-- 5. SUBJECT-LEVEL MARK RESULTS
-- ============================================

CREATE OR REPLACE VIEW public.assessment_mark_results
WITH (security_invoker = true)
AS
SELECT
  a.id AS assessment_id,
  a.school_id,
  a.title AS assessment_title,
  a.class_id,
  a.academic_year_id,
  a.term_id,
  s.id AS assessment_subject_id,
  s.class_subject_id,
  st.id AS student_id,
  st.admission_number,
  st.first_name,
  st.last_name,
  sub.name AS subject_name,
  am.id AS mark_id,
  am.score,
  s.max_score,
  am.mark_status,
  am.teacher_comment,
  am.entered_by,
  am.entered_at,
  gp.id AS grading_profile_id,
  gp.name AS grading_profile_name,
  CASE
    WHEN am.mark_status = 'marked'
    THEN ROUND((am.score / NULLIF(s.max_score, 0)) * 100, 2)
    ELSE NULL
  END AS percentage,
  gb.grade_label,
  gb.points,
  gb.aggregate_points,
  gb.comment_label
FROM public.assessment_marks am
JOIN public.assessment_subjects s
  ON s.id = am.assessment_subject_id
 AND s.school_id = am.school_id
JOIN public.assessments a
  ON a.id = s.assessment_id
 AND a.school_id = s.school_id
JOIN public.students st
  ON st.id = am.student_id
 AND st.school_id = am.school_id
JOIN public.class_subjects cs
  ON cs.id = s.class_subject_id
 AND cs.school_id = s.school_id
JOIN public.subjects sub
  ON sub.id = cs.subject_id
 AND sub.school_id = cs.school_id
LEFT JOIN public.grading_profiles gp
  ON gp.id = s.grading_profile_id
 AND gp.school_id = s.school_id
LEFT JOIN LATERAL (
  SELECT
    b.grade_label,
    b.points,
    b.aggregate_points,
    b.comment_label
  FROM public.grade_bands b
  WHERE b.grading_profile_id = gp.id
    AND b.school_id = gp.school_id
    AND am.mark_status = 'marked'
    AND (am.score / NULLIF(s.max_score, 0)) * gp.max_score
      BETWEEN b.min_score AND b.max_score
  ORDER BY b.sort_order, b.id
  LIMIT 1
) gb ON true;


-- ============================================
-- 6. STUDENT TOTALS AND RANKINGS
-- ============================================

CREATE OR REPLACE VIEW public.assessment_student_results
WITH (security_invoker = true)
AS
WITH student_totals AS (
  SELECT
    a.id AS assessment_id,
    a.school_id,
    a.title AS assessment_title,
    a.class_id,
    a.academic_year_id,
    a.term_id,
    st.id AS student_id,
    st.admission_number,
    st.first_name,
    st.last_name,

    COUNT(DISTINCT s.id) AS subject_count,

    COUNT(am.id) AS entered_subject_count,

    COUNT(am.id) FILTER (
      WHERE am.mark_status = 'marked'
    ) AS marked_subject_count,

    COUNT(am.id) FILTER (
      WHERE am.mark_status = 'absent'
    ) AS absent_subject_count,

    COUNT(am.id) FILTER (
      WHERE am.mark_status = 'exempt'
    ) AS exempt_subject_count,

    COUNT(am.id) FILTER (
      WHERE am.mark_status = 'missing'
    ) AS missing_subject_count,

    COALESCE(
      SUM(am.score) FILTER (
        WHERE am.mark_status = 'marked'
      ), 0
    ) AS total_score,

    SUM(s.max_score) AS total_max_score,

    ROUND(
      AVG((am.score / NULLIF(s.max_score, 0)) * 100)
      FILTER (WHERE am.mark_status = 'marked'),
      2
    ) AS average_percentage,

    SUM(gb.points) FILTER (
      WHERE am.mark_status = 'marked'
    ) AS total_points,

    SUM(gb.aggregate_points) FILTER (
      WHERE am.mark_status = 'marked'
    ) AS total_aggregate_points

  FROM public.assessments a
  JOIN public.students st
    ON st.school_id = a.school_id
   AND st.class_id = a.class_id
   AND (
     a.stream_id IS NULL
     OR st.stream_id = a.stream_id
   )
  JOIN public.assessment_subjects s
    ON s.assessment_id = a.id
   AND s.school_id = a.school_id
  LEFT JOIN public.assessment_marks am
    ON am.assessment_subject_id = s.id
   AND am.student_id = st.id
   AND am.school_id = a.school_id
  LEFT JOIN public.grading_profiles gp
    ON gp.id = s.grading_profile_id
   AND gp.school_id = s.school_id
  LEFT JOIN LATERAL (
    SELECT
      b.points,
      b.aggregate_points
    FROM public.grade_bands b
    WHERE b.grading_profile_id = gp.id
      AND b.school_id = gp.school_id
      AND am.mark_status = 'marked'
      AND (am.score / NULLIF(s.max_score, 0)) * gp.max_score
        BETWEEN b.min_score AND b.max_score
    ORDER BY b.sort_order, b.id
    LIMIT 1
  ) gb ON true

  GROUP BY
    a.id,
    a.school_id,
    a.title,
    a.class_id,
    a.academic_year_id,
    a.term_id,
    st.id,
    st.admission_number,
    st.first_name,
    st.last_name
),
ranked_results AS (
  SELECT
    *,
    DENSE_RANK() OVER (
      PARTITION BY assessment_id
      ORDER BY average_percentage DESC NULLS LAST
    ) AS class_position
  FROM student_totals
)
SELECT *
FROM ranked_results;


-- ============================================
-- 7. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION public.protect_assessment_mark_changes()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.validate_assessment_mark()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.enter_assessment_mark(
  uuid, uuid, numeric, text, text
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.enter_assessment_mark(
  uuid, uuid, numeric, text, text
)
TO authenticated;

GRANT SELECT ON public.assessment_mark_results
TO authenticated;

GRANT SELECT ON public.assessment_student_results
TO authenticated;


-- ============================================
-- 8. DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION public.enter_assessment_mark(
  uuid, uuid, numeric, text, text
) IS
'Securely enters or updates a student mark. Enforces school membership, teacher assignments, assessment status and mark validation.';

COMMENT ON VIEW public.assessment_mark_results IS
'Subject-level assessment results with percentage and configured grade-band information.';

COMMENT ON VIEW public.assessment_student_results IS
'Student assessment totals, completion counts, averages, points and class rankings.';


COMMIT;
