
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 023
-- SCHOOL REPORT TEMPLATES
-- ============================================

BEGIN;

-- ============================================
-- 1. REPORT TEMPLATES
-- ============================================

CREATE TABLE public.school_report_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    template_name TEXT NOT NULL,

    template_type TEXT NOT NULL
        CHECK (
            template_type IN (
                'classic_register',
                'modern_academic',
                'detailed_performance'
            )
        ),

    description TEXT,

    configuration JSONB NOT NULL DEFAULT '{}'::jsonb,

    is_default BOOLEAN NOT NULL DEFAULT false,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'archived')),

    created_by UUID
        REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT school_report_templates_name_unique
        UNIQUE (school_id, template_name),

    CONSTRAINT school_report_templates_id_school_unique
        UNIQUE (id, school_id),

    CONSTRAINT school_report_templates_configuration_check
        CHECK (jsonb_typeof(configuration) = 'object')
);

-- ============================================
-- 2. ONE ACTIVE DEFAULT TEMPLATE PER SCHOOL
-- ============================================

CREATE UNIQUE INDEX school_report_templates_one_default
ON public.school_report_templates(school_id)
WHERE is_default = true
  AND status = 'active';

-- ============================================
-- 3. INDEXES
-- ============================================

CREATE INDEX idx_school_report_templates_school
ON public.school_report_templates(school_id);

CREATE INDEX idx_school_report_templates_status
ON public.school_report_templates(school_id, status);

-- ============================================
-- 4. ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.school_report_templates
ENABLE ROW LEVEL SECURITY;

CREATE POLICY school_report_templates_member_select
ON public.school_report_templates
FOR SELECT
TO authenticated
USING (
    private.is_school_member(school_id)
);

REVOKE ALL PRIVILEGES
ON public.school_report_templates
FROM PUBLIC, anon, authenticated;

GRANT SELECT
ON public.school_report_templates
TO authenticated;

-- ============================================
-- 5. CREATE OR UPDATE TEMPLATE
-- ============================================

CREATE OR REPLACE FUNCTION public.save_school_report_template(
    p_school_id UUID,
    p_template_id UUID,
    p_template_name TEXT,
    p_template_type TEXT,
    p_description TEXT DEFAULT NULL,
    p_configuration JSONB DEFAULT '{}'::jsonb,
    p_is_default BOOLEAN DEFAULT false
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_template_id UUID;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT private.is_school_admin(p_school_id) THEN
        RAISE EXCEPTION
            'Only school owners and administrators can manage report templates.';
    END IF;

    IF p_template_name IS NULL
       OR length(trim(p_template_name)) = 0
       OR length(p_template_name) > 120 THEN
        RAISE EXCEPTION 'Invalid template name.';
    END IF;

    IF p_template_type NOT IN (
        'classic_register',
        'modern_academic',
        'detailed_performance'
    ) THEN
        RAISE EXCEPTION 'Unsupported report template type.';
    END IF;

    IF p_configuration IS NULL
       OR jsonb_typeof(p_configuration) <> 'object' THEN
        RAISE EXCEPTION 'Configuration must be a JSON object.';
    END IF;

    IF length(COALESCE(p_description, '')) > 500 THEN
        RAISE EXCEPTION 'Description is too long.';
    END IF;

    PERFORM pg_advisory_xact_lock(
        hashtextextended(p_school_id::text, 0)
    );

    IF p_template_id IS NULL THEN

        IF p_is_default THEN
            UPDATE public.school_report_templates
            SET is_default = false,
                updated_at = now()
            WHERE school_id = p_school_id
              AND is_default = true;
        END IF;

        INSERT INTO public.school_report_templates (
            school_id,
            template_name,
            template_type,
            description,
            configuration,
            is_default,
            created_by
        )
        VALUES (
            p_school_id,
            trim(p_template_name),
            p_template_type,
            p_description,
            p_configuration,
            p_is_default,
            v_actor
        )
        RETURNING id INTO v_template_id;

    ELSE

        PERFORM 1
        FROM public.school_report_templates
        WHERE id = p_template_id
          AND school_id = p_school_id
          AND status = 'active'
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Active template not found.';
        END IF;

        IF p_is_default THEN
            UPDATE public.school_report_templates
            SET is_default = false,
                updated_at = now()
            WHERE school_id = p_school_id
              AND is_default = true
              AND id <> p_template_id;
        END IF;

        UPDATE public.school_report_templates
        SET template_name = trim(p_template_name),
            template_type = p_template_type,
            description = p_description,
            configuration = p_configuration,
            is_default = p_is_default,
            updated_at = now()
        WHERE id = p_template_id
          AND school_id = p_school_id
        RETURNING id INTO v_template_id;

    END IF;

    RETURN v_template_id;
END;
$$;

-- ============================================
-- 6. ARCHIVE TEMPLATE
-- ============================================

CREATE OR REPLACE FUNCTION public.archive_school_report_template(
    p_school_id UUID,
    p_template_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF auth.uid() IS NULL
       OR NOT private.is_school_admin(p_school_id) THEN
        RAISE EXCEPTION 'Not authorized.';
    END IF;

    UPDATE public.school_report_templates
    SET status = 'archived',
        is_default = false,
        updated_at = now()
    WHERE id = p_template_id
      AND school_id = p_school_id
      AND status = 'active'
      AND is_default = false;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Template not found, already archived, or is the default template.';
    END IF;

    RETURN true;
END;
$$;

-- ============================================
-- 7. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.save_school_report_template(
    UUID, UUID, TEXT, TEXT, TEXT, JSONB, BOOLEAN
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.save_school_report_template(
    UUID, UUID, TEXT, TEXT, TEXT, JSONB, BOOLEAN
)
TO authenticated;

REVOKE ALL ON FUNCTION
public.archive_school_report_template(UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.archive_school_report_template(UUID, UUID)
TO authenticated;

COMMENT ON TABLE public.school_report_templates
IS 'School-specific report card templates and presentation settings.';

COMMIT;
