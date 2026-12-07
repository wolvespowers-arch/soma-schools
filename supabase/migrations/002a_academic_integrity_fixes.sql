
BEGIN;

-- 1. Correct the student-stream deletion rule.
ALTER TABLE public.students
DROP CONSTRAINT students_stream_id_class_id_school_id_fkey;

ALTER TABLE public.students
ADD CONSTRAINT students_stream_id_class_id_school_id_fkey
FOREIGN KEY (stream_id, class_id, school_id)
REFERENCES public.streams(id, class_id, school_id)
ON DELETE RESTRICT;

-- 2. Add academic year to teaching assignments.
ALTER TABLE public.teaching_assignments
ADD COLUMN academic_year_id uuid;

-- 3. Populate academic year from the assigned class.
UPDATE public.teaching_assignments ta
SET academic_year_id = c.academic_year_id
FROM public.class_subjects cs
JOIN public.classes c
  ON c.id = cs.class_id
 AND c.school_id = cs.school_id
WHERE ta.class_subject_id = cs.id
  AND ta.school_id = cs.school_id;

-- 4. Require an academic year.
ALTER TABLE public.teaching_assignments
ALTER COLUMN academic_year_id SET NOT NULL;

-- 5. Connect assignments to their academic year.
ALTER TABLE public.teaching_assignments
ADD CONSTRAINT teaching_assignments_academic_year_school_fkey
FOREIGN KEY (academic_year_id, school_id)
REFERENCES public.academic_years(id, school_id)
ON DELETE RESTRICT;

-- 6. Ensure assigned streams belong to the same school.
ALTER TABLE public.teaching_assignments
ADD CONSTRAINT teaching_assignments_stream_school_fkey
FOREIGN KEY (stream_id, school_id)
REFERENCES public.streams(id, school_id)
ON DELETE RESTRICT;

-- 7. Replace the old uniqueness rule.
ALTER TABLE public.teaching_assignments
DROP CONSTRAINT teaching_assignments_school_id_teacher_id_class_subject_id__key;

CREATE UNIQUE INDEX teaching_assignments_unique_without_stream
ON public.teaching_assignments
(school_id, teacher_id, class_subject_id, academic_year_id)
WHERE stream_id IS NULL;

CREATE UNIQUE INDEX teaching_assignments_unique_with_stream
ON public.teaching_assignments
(school_id, teacher_id, class_subject_id, academic_year_id, stream_id)
WHERE stream_id IS NOT NULL;

COMMIT;
