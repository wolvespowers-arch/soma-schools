
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 012: ACADEMIC CONFIGURATION HISTORY
-- PART 1: HISTORY TABLE
-- ============================================

CREATE TABLE IF NOT EXISTS public.academic_change_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  school_id UUID NOT NULL
    REFERENCES public.schools(id)
    ON DELETE RESTRICT,

  entity_table TEXT NOT NULL
    CHECK (
      entity_table IN (
        'academic_years',
        'academic_terms',
        'classes',
        'streams',
        'subjects',
        'class_subjects',
        'grading_profiles',
        'grade_bands',
        'grading_divisions',
        'teachers',
        'teaching_assignments'
      )
    ),

  record_id TEXT NOT NULL,

  operation TEXT NOT NULL
    CHECK (
      operation IN ('INSERT', 'UPDATE', 'DELETE')
    ),

  old_values JSONB,
  new_values JSONB,

  changed_by UUID
    REFERENCES auth.users(id)
    ON DELETE SET NULL,

  changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT academic_change_history_values_check
    CHECK (
      (operation = 'INSERT' AND old_values IS NULL)
      OR
      (operation = 'UPDATE'
        AND old_values IS NOT NULL
        AND new_values IS NOT NULL)
      OR
      (operation = 'DELETE' AND new_values IS NULL)
    )
);

-- Indexes for efficient history searches

CREATE INDEX IF NOT EXISTS
  idx_academic_history_school
ON public.academic_change_history(school_id);

CREATE INDEX IF NOT EXISTS
  idx_academic_history_entity
ON public.academic_change_history(
  school_id,
  entity_table,
  record_id
);

CREATE INDEX IF NOT EXISTS
  idx_academic_history_changed_at
ON public.academic_change_history(
  school_id,
  changed_at DESC
);

-- Enable row-level security

ALTER TABLE public.academic_change_history
ENABLE ROW LEVEL SECURITY;

-- Users cannot directly modify history records

REVOKE ALL PRIVILEGES
ON TABLE public.academic_change_history
FROM anon, authenticated;

GRANT SELECT
ON TABLE public.academic_change_history
TO authenticated;

-- School administrators can view their school's history

CREATE POLICY "School administrators view academic history"
ON public.academic_change_history
FOR SELECT
TO authenticated
USING (
  private.is_school_admin(school_id)
);
