
/* =========================================
   SOMA SCHOOLS
   MIGRATION 004 — ASSESSMENT SYSTEM
   ========================================= */

BEGIN;

-- 1. ASSESSMENTS

CREATE TABLE public.assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  academic_year_id uuid NOT NULL,
  term_id uuid NOT NULL,
  class_id uuid NOT NULL,

  title text NOT NULL,
  assessment_type text NOT NULL
    CHECK (
      assessment_type IN (
        'test',
        'quiz',
        'examination',
        'coursework',
        'project',
        'practical',
        'continuous_assessment',
        'other'
      )
    ),

  assessment_date date,
  description text,

  status text NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'published', 'archived')),

  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),

  FOREIGN KEY (academic_year_id, school_id)
    REFERENCES public.academic_years(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (term_id, school_id)
    REFERENCES public.academic_terms(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT
);

-- 2. SUBJECTS INCLUDED IN EACH ASSESSMENT

CREATE TABLE public.assessment_subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  assessment_id uuid NOT NULL,
  class_subject_id uuid NOT NULL,
  grading_profile_id uuid,

  max_score numeric(8,2) NOT NULL DEFAULT 100
    CHECK (max_score > 0),

  instructions text,
  sort_order integer NOT NULL DEFAULT 0,

  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, assessment_id, class_subject_id),

  FOREIGN KEY (assessment_id, school_id)
    REFERENCES public.assessments(id, school_id)
    ON DELETE CASCADE,

  FOREIGN KEY (class_subject_id, school_id)
    REFERENCES public.class_subjects(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (grading_profile_id, school_id)
    REFERENCES public.grading_profiles(id, school_id)
    ON DELETE RESTRICT
);

-- 3. STUDENT MARKS

CREATE TABLE public.assessment_marks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  assessment_subject_id uuid NOT NULL,
  student_id uuid NOT NULL,

  score numeric(8,2),

  mark_status text NOT NULL DEFAULT 'missing'
    CHECK (
      mark_status IN (
        'marked',
        'absent',
        'exempt',
        'missing'
      )
    ),

  teacher_comment text,

  entered_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  entered_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, assessment_subject_id, student_id),

  FOREIGN KEY (assessment_subject_id, school_id)
    REFERENCES public.assessment_subjects(id, school_id)
    ON DELETE CASCADE,

  FOREIGN KEY (student_id, school_id)
    REFERENCES public.students(id, school_id)
    ON DELETE RESTRICT,

  CHECK (
    (mark_status = 'marked' AND score IS NOT NULL AND score >= 0)
    OR
    (mark_status <> 'marked' AND score IS NULL)
  )
);

-- 4. INDEXES

CREATE INDEX idx_assessments_school_class
ON public.assessments(school_id, class_id);

CREATE INDEX idx_assessments_term
ON public.assessments(school_id, term_id);

CREATE INDEX idx_assessments_year
ON public.assessments(school_id, academic_year_id);

CREATE INDEX idx_assessment_subjects_assessment
ON public.assessment_subjects(school_id, assessment_id);

CREATE INDEX idx_assessment_marks_student
ON public.assessment_marks(school_id, student_id);

CREATE INDEX idx_assessment_marks_subject
ON public.assessment_marks(school_id, assessment_subject_id);

-- 5. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.assessments
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.assessment_subjects
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.assessment_marks
ENABLE ROW LEVEL SECURITY;

-- 6. SCHOOL MEMBER READ POLICIES

CREATE POLICY "School members view assessments"
ON public.assessments
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view assessment subjects"
ON public.assessment_subjects
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view assessment marks"
ON public.assessment_marks
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

-- 7. SCHOOL ADMIN WRITE POLICIES

CREATE POLICY "School admins manage assessments"
ON public.assessments
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage assessment subjects"
ON public.assessment_subjects
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage assessment marks"
ON public.assessment_marks
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

-- 8. TABLE PERMISSIONS

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.assessments,
   public.assessment_subjects,
   public.assessment_marks
TO authenticated;

-- 9. DATA INTEGRITY VALIDATION

CREATE OR REPLACE FUNCTION public.validate_assessment_relationships()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.academic_terms t
    WHERE t.id = NEW.term_id
      AND t.school_id = NEW.school_id
      AND t.academic_year_id = NEW.academic_year_id
  ) THEN
    RAISE EXCEPTION
      'The selected term does not belong to this academic year.';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_assessment_relationships
BEFORE INSERT OR UPDATE ON public.assessments
FOR EACH ROW
EXECUTE FUNCTION public.validate_assessment_relationships();


CREATE OR REPLACE FUNCTION public.validate_assessment_subject_class()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.assessments a
    JOIN public.class_subjects cs
      ON cs.class_id = a.class_id
     AND cs.school_id = a.school_id
    WHERE a.id = NEW.assessment_id
      AND a.school_id = NEW.school_id
      AND cs.id = NEW.class_subject_id
  ) THEN
    RAISE EXCEPTION
      'The subject must belong to the assessment class.';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_assessment_subject_class
BEFORE INSERT OR UPDATE ON public.assessment_subjects
FOR EACH ROW
EXECUTE FUNCTION public.validate_assessment_subject_class();


CREATE OR REPLACE FUNCTION public.validate_assessment_student_class()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  expected_max numeric(8,2);
BEGIN
  SELECT s.max_score
  INTO expected_max
  FROM public.assessment_subjects s
  WHERE s.id = NEW.assessment_subject_id
    AND s.school_id = NEW.school_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assessment subject not found.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.assessment_subjects s
    JOIN public.assessments a
      ON a.id = s.assessment_id
     AND a.school_id = s.school_id
    JOIN public.students st
      ON st.school_id = a.school_id
     AND st.class_id = a.class_id
    WHERE s.id = NEW.assessment_subject_id
      AND s.school_id = NEW.school_id
      AND st.id = NEW.student_id
  ) THEN
    RAISE EXCEPTION
      'The student must belong to the assessment class.';
  END IF;

  IF NEW.mark_status = 'marked'
     AND NEW.score > expected_max THEN
    RAISE EXCEPTION
      'The score cannot exceed the assessment maximum score.';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_assessment_student_class
BEFORE INSERT OR UPDATE ON public.assessment_marks
FOR EACH ROW
EXECUTE FUNCTION public.validate_assessment_student_class();

COMMIT;
  
