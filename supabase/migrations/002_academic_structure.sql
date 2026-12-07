
/* =========================================
   SOMA SCHOOLS
   MIGRATION 002 — ACADEMIC STRUCTURE
   ========================================= */

-- 1. ACADEMIC YEARS

CREATE TABLE public.academic_years (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL REFERENCES public.schools(id) ON DELETE CASCADE,
  name text NOT NULL,
  start_date date NOT NULL,
  end_date date NOT NULL,
  status text NOT NULL DEFAULT 'planned'
    CHECK (status IN ('planned', 'active', 'completed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, name),
  CHECK (end_date > start_date)
);

-- 2. ACADEMIC TERMS

CREATE TABLE public.academic_terms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  academic_year_id uuid NOT NULL,
  name text NOT NULL,
  term_number integer NOT NULL CHECK (term_number > 0),
  start_date date NOT NULL,
  end_date date NOT NULL,
  status text NOT NULL DEFAULT 'upcoming'
    CHECK (status IN ('upcoming', 'active', 'completed')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, academic_year_id, term_number),

  FOREIGN KEY (academic_year_id, school_id)
    REFERENCES public.academic_years(id, school_id)
    ON DELETE CASCADE,

  CHECK (end_date > start_date)
);

-- 3. CLASSES

CREATE TABLE public.classes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  academic_year_id uuid NOT NULL,
  name text NOT NULL,
  level text NOT NULL
    CHECK (level IN ('nursery', 'primary', 'secondary')),
  description text,
  sort_order integer NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, academic_year_id, name),

  FOREIGN KEY (academic_year_id, school_id)
    REFERENCES public.academic_years(id, school_id)
    ON DELETE CASCADE
);

-- 4. STREAMS

CREATE TABLE public.streams (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  class_id uuid NOT NULL,
  name text NOT NULL,
  description text,
  capacity integer CHECK (capacity IS NULL OR capacity > 0),
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (id, class_id, school_id),
  UNIQUE (school_id, class_id, name),

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE CASCADE
);

-- 5. SUBJECTS

CREATE TABLE public.subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL REFERENCES public.schools(id) ON DELETE CASCADE,
  name text NOT NULL,
  code text,
  category text NOT NULL DEFAULT 'core'
    CHECK (
      category IN (
        'core',
        'elective',
        'practical',
        'developmental',
        'other'
      )
    ),
  description text,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, name),
  UNIQUE (school_id, code)
);

-- 6. SUBJECTS OFFERED BY EACH CLASS

CREATE TABLE public.class_subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  class_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, class_id, subject_id),

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE CASCADE,

  FOREIGN KEY (subject_id, school_id)
    REFERENCES public.subjects(id, school_id)
    ON DELETE CASCADE
);

-- 7. STUDENTS

CREATE TABLE public.students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  class_id uuid NOT NULL,
  stream_id uuid,
  admission_number text NOT NULL,
  first_name text NOT NULL,
  last_name text NOT NULL,
  other_names text,
  date_of_admission date,
  status text NOT NULL DEFAULT 'active'
    CHECK (
      status IN ('active', 'inactive', 'transferred', 'graduated')
    ),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, admission_number),

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (stream_id, class_id, school_id)
    REFERENCES public.streams(id, class_id, school_id)
    ON DELETE SET NULL
);

-- 8. TEACHERS

CREATE TABLE public.teachers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL REFERENCES public.schools(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  staff_number text NOT NULL,
  first_name text NOT NULL,
  last_name text NOT NULL,
  other_names text,
  email text,
  phone text,
  employment_date date,
  employment_type text NOT NULL DEFAULT 'full_time'
    CHECK (
      employment_type IN (
        'full_time',
        'part_time',
        'contract',
        'temporary'
      )
    ),
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'inactive', 'on_leave', 'left')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, staff_number)
);

-- 9. TEACHING ASSIGNMENTS

CREATE TABLE public.teaching_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  class_subject_id uuid NOT NULL,
  stream_id uuid,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, teacher_id, class_subject_id, stream_id),

  FOREIGN KEY (teacher_id, school_id)
    REFERENCES public.teachers(id, school_id)
    ON DELETE CASCADE,

  FOREIGN KEY (class_subject_id, school_id)
    REFERENCES public.class_subjects(id, school_id)
    ON DELETE CASCADE
);

-- 10. INDEXES

CREATE INDEX idx_academic_years_school
  ON public.academic_years(school_id);

CREATE INDEX idx_terms_year
  ON public.academic_terms(school_id, academic_year_id);

CREATE INDEX idx_classes_year
  ON public.classes(school_id, academic_year_id);

CREATE INDEX idx_streams_class
  ON public.streams(school_id, class_id);

CREATE INDEX idx_subjects_school
  ON public.subjects(school_id);

CREATE INDEX idx_class_subjects_class
  ON public.class_subjects(school_id, class_id);

CREATE INDEX idx_students_class
  ON public.students(school_id, class_id);

CREATE INDEX idx_students_stream
  ON public.students(school_id, stream_id);

CREATE INDEX idx_teachers_school
  ON public.teachers(school_id);

CREATE INDEX idx_teaching_assignments_teacher
  ON public.teaching_assignments(school_id, teacher_id);

-- 11. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.academic_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_terms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.streams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teaching_assignments ENABLE ROW LEVEL SECURITY;

-- 12. SCHOOL MEMBER READ POLICIES

CREATE POLICY "School members view academic years"
ON public.academic_years FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view terms"
ON public.academic_terms FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view classes"
ON public.classes FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view streams"
ON public.streams FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view subjects"
ON public.subjects FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view class subjects"
ON public.class_subjects FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view students"
ON public.students FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view teachers"
ON public.teachers FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view teaching assignments"
ON public.teaching_assignments FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

-- 13. SCHOOL ADMIN WRITE POLICIES

CREATE POLICY "School admins manage academic years"
ON public.academic_years FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage terms"
ON public.academic_terms FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage classes"
ON public.classes FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage streams"
ON public.streams FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage subjects"
ON public.subjects FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage class subjects"
ON public.class_subjects FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage students"
ON public.students FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage teachers"
ON public.teachers FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage teaching assignments"
ON public.teaching_assignments FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

-- 14. GRANT TABLE ACCESS

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.academic_years,
   public.academic_terms,
   public.classes,
   public.streams,
   public.subjects,
   public.class_subjects,
   public.students,
   public.teachers,
   public.teaching_assignments
TO authenticated;
  
