
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 014
-- CLASSES, STREAMS AND SUBJECTS MANAGEMENT
-- ============================================

BEGIN;

-- ============================================
-- 1. PROTECT CLASS ACADEMIC YEAR RELATIONSHIP
-- ============================================

ALTER TABLE public.classes
DROP CONSTRAINT classes_academic_year_id_school_id_fkey;

ALTER TABLE public.classes
ADD CONSTRAINT classes_academic_year_id_school_id_fkey
FOREIGN KEY (academic_year_id, school_id)
REFERENCES public.academic_years(id, school_id)
ON DELETE RESTRICT;


-- ============================================
-- 2. PROTECT STREAM CLASS RELATIONSHIP
-- ============================================

ALTER TABLE public.streams
DROP CONSTRAINT streams_class_id_school_id_fkey;

ALTER TABLE public.streams
ADD CONSTRAINT streams_class_id_school_id_fkey
FOREIGN KEY (class_id, school_id)
REFERENCES public.classes(id, school_id)
ON DELETE RESTRICT;


-- ============================================
-- 3. PROTECT CLASS SUBJECT RELATIONSHIPS
-- ============================================

ALTER TABLE public.class_subjects
DROP CONSTRAINT class_subjects_class_id_school_id_fkey;

ALTER TABLE public.class_subjects
ADD CONSTRAINT class_subjects_class_id_school_id_fkey
FOREIGN KEY (class_id, school_id)
REFERENCES public.classes(id, school_id)
ON DELETE RESTRICT;

ALTER TABLE public.class_subjects
DROP CONSTRAINT class_subjects_subject_id_school_id_fkey;

ALTER TABLE public.class_subjects
ADD CONSTRAINT class_subjects_subject_id_school_id_fkey
FOREIGN KEY (subject_id, school_id)
REFERENCES public.subjects(id, school_id)
ON DELETE RESTRICT;


-- ============================================
-- 4. ADD CLASS SUBJECT STATUS
-- ============================================

ALTER TABLE public.class_subjects
ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'active';

ALTER TABLE public.class_subjects
DROP CONSTRAINT IF EXISTS class_subjects_status_check;

ALTER TABLE public.class_subjects
ADD CONSTRAINT class_subjects_status_check
CHECK (status IN ('active', 'inactive'));


-- ============================================
-- 5. ADD MANAGEMENT INDEXES
-- ============================================

CREATE INDEX IF NOT EXISTS idx_classes_school_year_status
ON public.classes (school_id, academic_year_id, status);

CREATE INDEX IF NOT EXISTS idx_streams_school_class_status
ON public.streams (school_id, class_id, status);

CREATE INDEX IF NOT EXISTS idx_subjects_school_status
ON public.subjects (school_id, status);

CREATE INDEX IF NOT EXISTS idx_class_subjects_school_status
ON public.class_subjects (school_id, status);

CREATE INDEX IF NOT EXISTS idx_class_subjects_subject
ON public.class_subjects (school_id, subject_id);


-- ============================================
-- 6. PREVENT PERMANENT DELETION OF
-- ACADEMIC CONFIGURATION RECORDS
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_academic_configuration_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION
    'Academic configuration records cannot be permanently deleted. Archive or deactivate the record instead.';
END;
$$;


-- ============================================
-- 7. PROTECT CLASSES
-- ============================================

DROP TRIGGER IF EXISTS prevent_class_deletion
ON public.classes;

CREATE TRIGGER prevent_class_deletion
BEFORE DELETE ON public.classes
FOR EACH ROW
EXECUTE FUNCTION public.prevent_academic_configuration_delete();


-- ============================================
-- 8. PROTECT STREAMS
-- ============================================

DROP TRIGGER IF EXISTS prevent_stream_deletion
ON public.streams;

CREATE TRIGGER prevent_stream_deletion
BEFORE DELETE ON public.streams
FOR EACH ROW
EXECUTE FUNCTION public.prevent_academic_configuration_delete();


-- ============================================
-- 9. PROTECT SUBJECTS
-- ============================================

DROP TRIGGER IF EXISTS prevent_subject_deletion
ON public.subjects;

CREATE TRIGGER prevent_subject_deletion
BEFORE DELETE ON public.subjects
FOR EACH ROW
EXECUTE FUNCTION public.prevent_academic_configuration_delete();


-- ============================================
-- 10. PROTECT CLASS SUBJECT ASSIGNMENTS
-- ============================================

DROP TRIGGER IF EXISTS prevent_class_subject_deletion
ON public.class_subjects;

CREATE TRIGGER prevent_class_subject_deletion
BEFORE DELETE ON public.class_subjects
FOR EACH ROW
EXECUTE FUNCTION public.prevent_academic_configuration_delete();


-- ============================================
-- 11. DOCUMENT MANAGEMENT RULES
-- ============================================

COMMENT ON COLUMN public.classes.status IS
'Active or inactive class. Preserve historical academic records.';

COMMENT ON COLUMN public.streams.status IS
'Active or inactive stream. Preserve historical academic records.';

COMMENT ON COLUMN public.subjects.status IS
'Active or inactive subject. Preserve historical academic records.';

COMMENT ON COLUMN public.class_subjects.status IS
'Active or inactive subject assignment for a class.';

COMMENT ON FUNCTION public.prevent_academic_configuration_delete() IS
'Prevents permanent deletion of academic configuration records. Use inactive status instead.';


COMMIT;

-- ============================================
-- END MIGRATION 014
-- ============================================
 
