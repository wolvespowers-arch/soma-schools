
/* =========================================
   SOMA SCHOOLS
   MIGRATION 009 — TEACHER REPORT SUBJECTS
   ========================================= */

BEGIN;

-- 1. LINK REPORT RESULTS TO REAL SCHOOL SUBJECTS

ALTER TABLE public.report_card_subjects
ADD COLUMN subject_id uuid;

ALTER TABLE public.report_card_subjects
ADD CONSTRAINT report_card_subjects_subject_fk
FOREIGN KEY (subject_id, school_id)
REFERENCES public.subjects(id, school_id)
ON DELETE RESTRICT;

CREATE INDEX idx_report_card_subjects_subject
ON public.report_card_subjects(school_id, subject_id);

-- 2. TEACHERS CAN ADD RESULTS FOR ASSIGNED SUBJECTS

CREATE POLICY "Assigned teachers add report subjects"
ON public.report_card_subjects
FOR INSERT
TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.report_cards rc
    JOIN public.school_memberships m
      ON m.school_id = rc.school_id
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.school_id = t.school_id
     AND ta.teacher_id = t.id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    WHERE rc.id = report_card_subjects.report_card_id
      AND rc.school_id = report_card_subjects.school_id
      AND rc.class_id = cs.class_id
      AND cs.subject_id = report_card_subjects.subject_id
      AND ta.academic_year_id = rc.academic_year_id
      AND ta.status = 'active'
      AND t.status = 'active'
      AND m.user_id = (SELECT auth.uid())
      AND m.role = 'teacher'
      AND m.status = 'active'
  )
);

-- 3. TEACHERS CAN EDIT THEIR ASSIGNED SUBJECT RESULTS

CREATE POLICY "Assigned teachers update report subjects"
ON public.report_card_subjects
FOR UPDATE
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.report_cards rc
    JOIN public.school_memberships m
      ON m.school_id = rc.school_id
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.school_id = t.school_id
     AND ta.teacher_id = t.id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    WHERE rc.id = report_card_subjects.report_card_id
      AND rc.school_id = report_card_subjects.school_id
      AND rc.class_id = cs.class_id
      AND cs.subject_id = report_card_subjects.subject_id
      AND ta.academic_year_id = rc.academic_year_id
      AND ta.status = 'active'
      AND t.status = 'active'
      AND m.user_id = (SELECT auth.uid())
      AND m.role = 'teacher'
      AND m.status = 'active'
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.report_cards rc
    JOIN public.school_memberships m
      ON m.school_id = rc.school_id
    JOIN public.teachers t
      ON t.school_id = m.school_id
     AND t.user_id = m.user_id
    JOIN public.teaching_assignments ta
      ON ta.school_id = t.school_id
     AND ta.teacher_id = t.id
    JOIN public.class_subjects cs
      ON cs.id = ta.class_subject_id
     AND cs.school_id = ta.school_id
    WHERE rc.id = report_card_subjects.report_card_id
      AND rc.school_id = report_card_subjects.school_id
      AND rc.class_id = cs.class_id
      AND cs.subject_id = report_card_subjects.subject_id
      AND ta.academic_year_id = rc.academic_year_id
      AND ta.status = 'active'
      AND t.status = 'active'
      AND m.user_id = (SELECT auth.uid())
      AND m.role = 'teacher'
      AND m.status = 'active'
  )
);

COMMIT;
