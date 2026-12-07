
/* =========================================
   SOMA SCHOOLS
   MIGRATION 006 — SOMA AI
   ========================================= */

BEGIN;

-- 1. AI-GENERATED INSIGHTS

CREATE TABLE public.ai_insights (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL,

  academic_year_id uuid,
  term_id uuid,
  class_id uuid,
  student_id uuid,

  insight_type text NOT NULL
    CHECK (
      insight_type IN (
        'student_performance',
        'class_performance',
        'subject_performance',
        'learning_gap',
        'improvement',
        'teacher_assistance',
        'school_overview',
        'other'
      )
    ),

  scope text NOT NULL
    CHECK (scope IN ('student', 'class', 'school')),

  title text NOT NULL,
  summary text NOT NULL,

  findings jsonb NOT NULL DEFAULT '[]'::jsonb,
  recommendations jsonb NOT NULL DEFAULT '[]'::jsonb,
  evidence jsonb NOT NULL DEFAULT '[]'::jsonb,

  status text NOT NULL DEFAULT 'generated'
    CHECK (
      status IN ('generated', 'reviewed', 'archived')
    ),

  model_name text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  FOREIGN KEY (academic_year_id, school_id)
    REFERENCES public.academic_years(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (term_id, school_id)
    REFERENCES public.academic_terms(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (class_id, school_id)
    REFERENCES public.classes(id, school_id)
    ON DELETE RESTRICT,

  FOREIGN KEY (student_id, school_id)
    REFERENCES public.students(id, school_id)
    ON DELETE RESTRICT,

  CHECK (
    (scope = 'student' AND student_id IS NOT NULL)
    OR
    (scope = 'class' AND class_id IS NOT NULL)
    OR
    (scope = 'school' AND class_id IS NULL AND student_id IS NULL)
  ),

  CHECK (jsonb_typeof(findings) = 'array'),
  CHECK (jsonb_typeof(recommendations) = 'array'),
  CHECK (jsonb_typeof(evidence) = 'array')
);

-- 2. AI USAGE LIMITS

CREATE TABLE public.ai_usage_limits (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL
    REFERENCES public.schools(id) ON DELETE CASCADE,

  monthly_request_limit integer NOT NULL DEFAULT 100
    CHECK (monthly_request_limit >= 0),

  monthly_token_limit bigint NOT NULL DEFAULT 100000
    CHECK (monthly_token_limit >= 0),

  enabled boolean NOT NULL DEFAULT true,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  UNIQUE (school_id)
);

-- 3. AI USAGE RECORDS

CREATE TABLE public.ai_usage_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id uuid NOT NULL
    REFERENCES public.schools(id) ON DELETE CASCADE,

  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,

  operation text NOT NULL
    CHECK (
      operation IN (
        'student_analysis',
        'class_analysis',
        'subject_analysis',
        'school_analysis',
        'teacher_assistance',
        'other'
      )
    ),

  request_status text NOT NULL DEFAULT 'completed'
    CHECK (
      request_status IN ('completed', 'failed', 'blocked')
    ),

  input_tokens integer NOT NULL DEFAULT 0
    CHECK (input_tokens >= 0),

  output_tokens integer NOT NULL DEFAULT 0
    CHECK (output_tokens >= 0),

  total_tokens bigint GENERATED ALWAYS AS
    (input_tokens::bigint + output_tokens::bigint) STORED,

  estimated_cost numeric(12,6) NOT NULL DEFAULT 0
    CHECK (estimated_cost >= 0),

  model_name text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 4. INDEXES

CREATE INDEX idx_ai_insights_school
ON public.ai_insights(school_id);

CREATE INDEX idx_ai_insights_class
ON public.ai_insights(school_id, class_id);

CREATE INDEX idx_ai_insights_student
ON public.ai_insights(school_id, student_id);

CREATE INDEX idx_ai_insights_created
ON public.ai_insights(school_id, created_at DESC);

CREATE INDEX idx_ai_usage_school_date
ON public.ai_usage_records(school_id, created_at DESC);

CREATE INDEX idx_ai_usage_user
ON public.ai_usage_records(school_id, user_id);

-- 5. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.ai_insights
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_usage_limits
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ai_usage_records
ENABLE ROW LEVEL SECURITY;

-- 6. SCHOOL MEMBER READ POLICIES

CREATE POLICY "School members view AI insights"
ON public.ai_insights
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

CREATE POLICY "School members view AI usage limits"
ON public.ai_usage_limits
FOR SELECT TO authenticated
USING (private.is_school_member(school_id));

-- 7. SCHOOL ADMIN MANAGEMENT POLICIES

CREATE POLICY "School admins manage AI insights"
ON public.ai_insights
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

CREATE POLICY "School admins manage AI usage limits"
ON public.ai_usage_limits
FOR ALL TO authenticated
USING (private.is_school_admin(school_id))
WITH CHECK (private.is_school_admin(school_id));

-- 8. SCHOOL ADMIN USAGE HISTORY

CREATE POLICY "School admins view AI usage records"
ON public.ai_usage_records
FOR SELECT TO authenticated
USING (private.is_school_admin(school_id));

-- 9. TABLE PERMISSIONS

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.ai_insights,
   public.ai_usage_limits
TO authenticated;

GRANT SELECT
ON public.ai_usage_records
TO authenticated;

COMMIT;
