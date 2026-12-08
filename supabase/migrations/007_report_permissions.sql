
/* =========================================
   SOMA SCHOOLS
   MIGRATION 007 — REPORT PERMISSIONS
   ========================================= */

BEGIN;

-- 1. TEACHERS CAN CREATE REPORTS
-- Only for classes they are actively assigned to.

CREATE POLICY "Assigned teachers create reports"
ON public.report_cards
FOR INSERT
TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.school_memberships m
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.teacher_id = t.id
     AND ta.school_id = t.school_id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    JOIN public.students s
      ON s.id = report_cards.student_id
     AND s.school_id = report_cards.school_id
     AND s.class_id = report_cards.class_id
    WHERE m.user_id = (SELECT auth.uid())
      AND m.school_id = report_cards.school_id
      AND m.role = 'teacher'
      AND m.status = 'active'
      AND t.status = 'active'
      AND ta.status = 'active'
      AND ta.academic_year_id = report_cards.academic_year_id
      AND cs.class_id = report_cards.class_id
  )
);

-- 2. TEACHERS CAN EDIT AND PUBLISH
-- Reports belonging to their assigned classes.

CREATE POLICY "Assigned teachers update reports"
ON public.report_cards
FOR UPDATE
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.school_memberships m
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.teacher_id = t.id
     AND ta.school_id = t.school_id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    WHERE m.user_id = (SELECT auth.uid())
      AND m.school_id = report_cards.school_id
      AND m.role = 'teacher'
      AND m.status = 'active'
      AND t.status = 'active'
      AND ta.status = 'active'
      AND ta.academic_year_id = report_cards.academic_year_id
      AND cs.class_id = report_cards.class_id
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.school_memberships m
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.teacher_id = t.id
     AND ta.school_id = t.school_id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    JOIN public.students s
      ON s.id = report_cards.student_id
     AND s.school_id = report_cards.school_id
     AND s.class_id = report_cards.class_id
    WHERE m.user_id = (SELECT auth.uid())
      AND m.school_id = report_cards.school_id
      AND m.role = 'teacher'
      AND m.status = 'active'
      AND t.status = 'active'
      AND ta.status = 'active'
      AND ta.academic_year_id = report_cards.academic_year_id
      AND cs.class_id = report_cards.class_id
  )
);

COMMIT;
  
