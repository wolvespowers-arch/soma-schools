
/* =========================================
   SOMA SCHOOLS
   MIGRATION 003 — GRADING SYSTEM
   ========================================= */

BEGIN;

-- 1. GRADING PROFILES

CREATE TABLE public.grading_profiles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL
    REFERENCES public.schools(id) ON DELETE CASCADE,

  name text NOT NULL,
  academic_level text NOT NULL
    CHECK (academic_level IN ('nursery', 'primary', 'secondary')),

  assessment_model text NOT NULL
    CHECK (
      assessment_model IN (
        'developmental',
        'primary_marks',
        'competency',
        'traditional_grades'
      )
    ),

  max_score numeric(8,2) NOT NULL DEFAULT 100
    CHECK (max_score > 0),

  version integer NOT NULL DEFAULT 1
    CHECK (version > 0),

  is_default boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),

  description text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, name, version)
);

-- 2. GRADE BANDS

CREATE TABLE public.grade_bands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  grading_profile_id uuid NOT NULL,

  grade_label text NOT NULL,
  min_score numeric(8,2) NOT NULL,
  max_score numeric(8,2) NOT NULL,

  points numeric(8,2),
  aggregate_points numeric(8,2),
  comment_label text,
  sort_order integer NOT NULL DEFAULT 0,

  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, grading_profile_id, grade_label),

  FOREIGN KEY (grading_profile_id, school_id)
    REFERENCES public.grading_profiles(id, school_id)
    ON DELETE CASCADE,

  CHECK (min_score >= 0),
  CHECK (max_score >= min_score),
  CHECK (points IS NULL OR points >= 0),
  CHECK (aggregate_points IS NULL OR aggregate_points >= 0)
);

-- 3. DIVISION RULES

CREATE TABLE public.grading_divisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,
  grading_profile_id uuid NOT NULL,

  division_label text NOT NULL,
  min_aggregate numeric(10,2) NOT NULL,
  max_aggregate numeric(10,2) NOT NULL,

  sort_order integer NOT NULL DEFAULT 0,
  description text,

  created_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (id, school_id),
  UNIQUE (school_id, grading_profile_id, division_label),

  FOREIGN KEY (grading_profile_id, school_id)
    REFERENCES public.grading_profiles(id, school_id)
    ON DELETE CASCADE,

  CHECK (min_aggregate >= 0),
  CHECK (max_aggregate >= min_aggregate)
);

-- 4. INDEXES

CREATE INDEX idx_grading_profiles_school
ON public.grading_profiles(school_id);

CREATE INDEX idx_grade_bands_profile
ON public.grade_bands(school_id, grading_profile_id);

CREATE INDEX idx_grading_divisions_profile
ON public.grading_divisions(school_id, grading_profile_id);

-- 5. ROW LEVEL SECURITY

ALTER TABLE public.grading_profiles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.grade_bands
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.grading_divisions
ENABLE ROW LEVEL SECURITY;

-- 6. SCHOOL MEMBER READ POLICIES

CREATE POLICY "School members view grading profiles"
ON public.grading_profiles
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view grade bands"
ON public.grade_bands
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view grading divisions"
ON public.grading_divisions
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

-- 7. SCHOOL ADMIN WRITE POLICIES

CREATE POLICY "School admins manage grading profiles"
ON public.grading_profiles
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage grade bands"
ON public.grade_bands
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage grading divisions"
ON public.grading_divisions
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

-- 8. TABLE PERMISSIONS

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.grading_profiles,
   public.grade_bands,
   public.grading_divisions
TO authenticated;

COMMIT;
  
