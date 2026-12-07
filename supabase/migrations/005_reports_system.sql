
/* =========================================
   SOMA SCHOOLS
   MIGRATION 005 — REPORTS SYSTEM
   ========================================= */

BEGIN;

-- 1. STUDENT REPORT CARDS

CREATE TABLE public.report_cards (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  student_id uuid NOT NULL,
  class_id uuid NOT NULL,
  academic_year_id uuid NOT NULL,
  term_id uuid NOT NULL,
  grading_profile_id uuid,

  report_title text NOT NULL DEFAULT 'Student Report',

  overall_score numeric(10,2),
  overall_average numeric(8,2),
  total_points numeric(10,2),
  aggregate numeric(10,2),
  division text,

  teacher_comment text,
  head_teacher_comment text,

  status text NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'reviewed', 'published')),

  generated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  published_at timestamptz,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, student_id, academic_year_id, term_id),

  FOREIGN KEY (student_id, school_id)
    REFERENCES public.students(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (academic_year_id, school_id)
    REFERENCES public.academic_years(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (term_id, school_id)
    REFERENCES public.academic_terms(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (grading_profile_id, school_id)
    REFERENCES public.grading_profiles(id, school_id)
    ON DELETE RESTRICT
);

-- 2. SUBJECT RESULTS ON REPORT CARDS

CREATE TABLE public.report_card_subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  report_card_id uuid NOT NULL,

  subject_name text NOT NULL,
  subject_code text,

  score numeric(8,2),
  max_score numeric(8,2),

  grade_label text,
  points numeric(8,2),
  aggregate_points numeric(8,2),

  result_status text NOT NULL DEFAULT 'available'
    CHECK (
      result_status IN (
        'available',
        'absent',
        'exempt',
        'missing',
        'developmental'
      )
    ),

  teacher_comment text,
  sort_order integer NOT NULL DEFAULT 0,

  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, report_card_id, subject_name),

  FOREIGN KEY (report_card_id, school_id)
    REFERENCES public.report_cards(id, school_id)
    ON DELETE CASCADE,

  CHECK (score IS NULL OR score >= 0),
  CHECK (max_score IS NULL OR max_score > 0),
  CHECK (
    score IS NULL
    OR max_score IS NULL
    OR score <= max_score
  )
);

-- 3. REPORT PUBLICATION HISTORY

CREATE TABLE public.report_publication_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  report_card_id uuid NOT NULL,

  action text NOT NULL
    CHECK (action IN ('published', 'unpublished', 'revised')),

  performed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  notes text,

  created_at timestamptz NOT NULL DEFAULT now(),

  FOREIGN KEY (report_card_id, school_id)
    REFERENCES public.report_cards(id, school_id)
    ON DELETE CASCADE
);

-- 4. INDEXES

CREATE INDEX idx_report_cards_student
ON public.report_cards(school_id, student_id);

CREATE INDEX idx_report_cards_class_term
ON public.report_cards(school_id, class_id, term_id);

CREATE INDEX idx_report_cards_year
ON public.report_cards(school_id, academic_year_id);

CREATE INDEX idx_report_card_subjects_card
ON public.report_card_subjects(school_id, report_card_id);

CREATE INDEX idx_report_history_card
ON public.report_publication_history(school_id, report_card_id);

-- 5. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.report_cards
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.report_card_subjects
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.report_publication_history
ENABLE ROW LEVEL SECURITY;

-- 6. SCHOOL MEMBER READ POLICIES

CREATE POLICY "School members view report cards"
ON public.report_cards
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view report subjects"
ON public.report_card_subjects
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view report history"
ON public.report_publication_history
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

-- 7. SCHOOL ADMIN WRITE POLICIES

CREATE POLICY "School admins manage report cards"
ON public.report_cards
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage report subjects"
ON public.report_card_subjects
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage report history"
ON public.report_publication_history
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

-- 8. TABLE PERMISSIONS

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.report_cards,
   public.report_card_subjects,
   public.report_publication_history
TO authenticated;

COMMIT;
  
