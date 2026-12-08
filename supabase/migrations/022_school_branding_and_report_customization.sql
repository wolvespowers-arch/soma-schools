
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 022
-- SCHOOL BRANDING AND REPORT CUSTOMIZATION
-- ============================================

BEGIN;

-- ============================================
-- 1. SCHOOL BRANDING TABLE
-- ============================================

CREATE TABLE IF NOT EXISTS public.school_branding (
    school_id UUID PRIMARY KEY
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    logo_url TEXT,
    stamp_url TEXT,

    address TEXT,
    phone TEXT,
    email TEXT,
    website TEXT,

    motto TEXT,

    report_title TEXT NOT NULL
        DEFAULT 'STUDENT REPORT',

    report_footer TEXT,

    primary_color TEXT NOT NULL
        DEFAULT '#172554',

    secondary_color TEXT NOT NULL
        DEFAULT '#2563EB',

    headteacher_name TEXT,
    signature_label TEXT
        DEFAULT 'Headteacher',

    updated_by UUID
        REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT school_branding_primary_color_check
        CHECK (primary_color ~ '^#[0-9A-Fa-f]{6}$'),

    CONSTRAINT school_branding_secondary_color_check
        CHECK (secondary_color ~ '^#[0-9A-Fa-f]{6}$')
);

-- ============================================
-- 2. ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.school_branding
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS school_branding_member_select
ON public.school_branding;

CREATE POLICY school_branding_member_select
ON public.school_branding
FOR SELECT
TO authenticated
USING (
    private.is_school_member(school_id)
);

-- Only the secure RPC below can modify branding.
REVOKE ALL PRIVILEGES
ON public.school_branding
FROM PUBLIC, anon, authenticated;

GRANT SELECT
ON public.school_branding
TO authenticated;

-- ============================================
-- 3. SECURE BRANDING UPDATE FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION public.update_school_branding(
    p_school_id UUID,
    p_branding JSONB
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_result UUID;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT private.is_school_admin(p_school_id) THEN
        RAISE EXCEPTION
            'Only school owners and administrators can change branding.';
    END IF;

    IF p_branding IS NULL
       OR jsonb_typeof(p_branding) <> 'object' THEN
        RAISE EXCEPTION
            'Branding settings must be a JSON object.';
    END IF;

    IF length(COALESCE(p_branding->>'logo_url', '')) > 2048
       OR length(COALESCE(p_branding->>'stamp_url', '')) > 2048
       OR length(COALESCE(p_branding->>'address', '')) > 500
       OR length(COALESCE(p_branding->>'phone', '')) > 50
       OR length(COALESCE(p_branding->>'email', '')) > 254
       OR length(COALESCE(p_branding->>'website', '')) > 2048
       OR length(COALESCE(p_branding->>'motto', '')) > 300
       OR length(COALESCE(p_branding->>'report_title', '')) > 150
       OR length(COALESCE(p_branding->>'report_footer', '')) > 500
       OR length(COALESCE(p_branding->>'headteacher_name', '')) > 150
       OR length(COALESCE(p_branding->>'signature_label', '')) > 100
    THEN
        RAISE EXCEPTION
            'One or more branding fields exceed their allowed length.';
    END IF;

    IF COALESCE(p_branding->>'primary_color', '#172554')
       !~ '^#[0-9A-Fa-f]{6}$' THEN
        RAISE EXCEPTION 'Invalid primary colour.';
    END IF;

    IF COALESCE(p_branding->>'secondary_color', '#2563EB')
       !~ '^#[0-9A-Fa-f]{6}$' THEN
        RAISE EXCEPTION 'Invalid secondary colour.';
    END IF;

    INSERT INTO public.school_branding (
        school_id,
        logo_url,
        stamp_url,
        address,
        phone,
        email,
        website,
        motto,
        report_title,
        report_footer,
        primary_color,
        secondary_color,
        headteacher_name,
        signature_label,
        updated_by,
        updated_at
    )
    VALUES (
        p_school_id,
        NULLIF(p_branding->>'logo_url', ''),
        NULLIF(p_branding->>'stamp_url', ''),
        NULLIF(p_branding->>'address', ''),
        NULLIF(p_branding->>'phone', ''),
        NULLIF(p_branding->>'email', ''),
        NULLIF(p_branding->>'website', ''),
        NULLIF(p_branding->>'motto', ''),
        COALESCE(
            NULLIF(p_branding->>'report_title', ''),
            'STUDENT REPORT'
        ),
        NULLIF(p_branding->>'report_footer', ''),
        COALESCE(p_branding->>'primary_color', '#172554'),
        COALESCE(p_branding->>'secondary_color', '#2563EB'),
        NULLIF(p_branding->>'headteacher_name', ''),
        COALESCE(
            NULLIF(p_branding->>'signature_label', ''),
            'Headteacher'
        ),
        v_actor,
        now()
    )
    ON CONFLICT (school_id)
    DO UPDATE SET
        logo_url = EXCLUDED.logo_url,
        stamp_url = EXCLUDED.stamp_url,
        address = EXCLUDED.address,
        phone = EXCLUDED.phone,
        email = EXCLUDED.email,
        website = EXCLUDED.website,
        motto = EXCLUDED.motto,
        report_title = EXCLUDED.report_title,
        report_footer = EXCLUDED.report_footer,
        primary_color = EXCLUDED.primary_color,
        secondary_color = EXCLUDED.secondary_color,
        headteacher_name = EXCLUDED.headteacher_name,
        signature_label = EXCLUDED.signature_label,
        updated_by = EXCLUDED.updated_by,
        updated_at = now()
    RETURNING school_id INTO v_result;

    RETURN v_result;
END;
$$;

-- ============================================
-- 4. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.update_school_branding(UUID, JSONB)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.update_school_branding(UUID, JSONB)
TO authenticated;

COMMENT ON TABLE public.school_branding
IS 'Custom school identity and report presentation settings.';

COMMENT ON FUNCTION
public.update_school_branding(UUID, JSONB)
IS 'Securely creates or updates school branding settings.';

COMMIT;
