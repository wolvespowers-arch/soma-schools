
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

-- ============================================
-- PART 2: AUTOMATIC HISTORY RECORDING
-- ============================================

CREATE OR REPLACE FUNCTION public.record_academic_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_old JSONB;
  v_new JSONB;
  v_row JSONB;
  v_school_id UUID;
  v_record_id TEXT;
  v_operation TEXT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_new := pg_catalog.to_jsonb(NEW);
    v_row := v_new;
    v_operation := 'INSERT';

  ELSIF TG_OP = 'UPDATE' THEN
    v_old := pg_catalog.to_jsonb(OLD);
    v_new := pg_catalog.to_jsonb(NEW);
    v_row := v_new;
    v_operation := 'UPDATE';

  ELSIF TG_OP = 'DELETE' THEN
    v_old := pg_catalog.to_jsonb(OLD);
    v_row := v_old;
    v_operation := 'DELETE';
  END IF;

  v_school_id := (v_row ->> 'school_id')::UUID;
  v_record_id := v_row ->> 'id';

  IF v_school_id IS NULL OR v_record_id IS NULL THEN
    RAISE EXCEPTION
      'Cannot record academic change without school_id and record id';
  END IF;

  INSERT INTO public.academic_change_history (
    school_id,
    entity_table,
    record_id,
    operation,
    old_values,
    new_values,
    changed_by,
    changed_at
  )
  VALUES (
    v_school_id,
    TG_TABLE_NAME,
    v_record_id,
    v_operation,
    v_old,
    v_new,
    auth.uid(),
    NOW()
  );

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.record_academic_change()
FROM PUBLIC, anon, authenticated;


-- ============================================
-- ATTACH HISTORY TRIGGERS
-- ============================================

DROP TRIGGER IF EXISTS audit_academic_years
ON public.academic_years;

CREATE TRIGGER audit_academic_years
AFTER INSERT OR UPDATE OR DELETE
ON public.academic_years
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_academic_terms
ON public.academic_terms;

CREATE TRIGGER audit_academic_terms
AFTER INSERT OR UPDATE OR DELETE
ON public.academic_terms
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_classes
ON public.classes;

CREATE TRIGGER audit_classes
AFTER INSERT OR UPDATE OR DELETE
ON public.classes
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_streams
ON public.streams;

CREATE TRIGGER audit_streams
AFTER INSERT OR UPDATE OR DELETE
ON public.streams
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_subjects
ON public.subjects;

CREATE TRIGGER audit_subjects
AFTER INSERT OR UPDATE OR DELETE
ON public.subjects
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_class_subjects
ON public.class_subjects;

CREATE TRIGGER audit_class_subjects
AFTER INSERT OR UPDATE OR DELETE
ON public.class_subjects
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_grading_profiles
ON public.grading_profiles;

CREATE TRIGGER audit_grading_profiles
AFTER INSERT OR UPDATE OR DELETE
ON public.grading_profiles
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_grade_bands
ON public.grade_bands;

CREATE TRIGGER audit_grade_bands
AFTER INSERT OR UPDATE OR DELETE
ON public.grade_bands
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_grading_divisions
ON public.grading_divisions;

CREATE TRIGGER audit_grading_divisions
AFTER INSERT OR UPDATE OR DELETE
ON public.grading_divisions
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_teachers
ON public.teachers;

CREATE TRIGGER audit_teachers
AFTER INSERT OR UPDATE OR DELETE
ON public.teachers
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();


DROP TRIGGER IF EXISTS audit_teaching_assignments
ON public.teaching_assignments;

CREATE TRIGGER audit_teaching_assignments
AFTER INSERT OR UPDATE OR DELETE
ON public.teaching_assignments
FOR EACH ROW
EXECUTE FUNCTION public.record_academic_change();

-- ============================================
-- PART 3: PERMANENT ACADEMIC HISTORY PROTECTION
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_academic_history_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION
    'Academic history is permanent and cannot be edited or deleted. Record a new change to correct previous information.';
END;
$$;

REVOKE ALL ON FUNCTION public.prevent_academic_history_changes()
FROM PUBLIC, anon, authenticated;


-- Prevent UPDATE and DELETE of history records.

DROP TRIGGER IF EXISTS protect_academic_history
ON public.academic_change_history;

CREATE TRIGGER protect_academic_history
BEFORE UPDATE OR DELETE
ON public.academic_change_history
FOR EACH ROW
EXECUTE FUNCTION public.prevent_academic_history_changes();


-- Ensure ordinary users cannot directly modify history.

REVOKE ALL PRIVILEGES
ON TABLE public.academic_change_history
FROM anon, authenticated;

GRANT SELECT
ON TABLE public.academic_change_history
TO authenticated;
