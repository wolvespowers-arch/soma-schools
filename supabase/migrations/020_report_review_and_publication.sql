
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 020
-- REPORT REVIEW AND PUBLICATION
-- ============================================

BEGIN;

-- ============================================
-- 1. REPORT REVIEW METADATA
-- ============================================

ALTER TABLE public.report_cards
ADD COLUMN IF NOT EXISTS reviewed_by UUID
REFERENCES auth.users(id) ON DELETE RESTRICT;

ALTER TABLE public.report_cards
ADD COLUMN IF NOT EXISTS reviewed_at TIMESTAMPTZ;

ALTER TABLE public.report_cards
ADD COLUMN IF NOT EXISTS published_by UUID
REFERENCES auth.users(id) ON DELETE RESTRICT;

-- ============================================
-- 2. REPORT REVIEW HISTORY
-- ============================================

CREATE TABLE IF NOT EXISTS public.report_review_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    school_id UUID NOT NULL
        REFERENCES public.schools(id) ON DELETE RESTRICT,

    report_card_id UUID NOT NULL,

    action TEXT NOT NULL
        CHECK (action IN ('reviewed')),

    comment TEXT,

    performed_by UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT report_review_history_report_fk
        FOREIGN KEY (report_card_id, school_id)
        REFERENCES public.report_cards(id, school_id)
        ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_report_review_history_report
ON public.report_review_history(school_id, report_card_id);

ALTER TABLE public.report_review_history
ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS report_review_history_select
ON public.report_review_history;

CREATE POLICY report_review_history_select
ON public.report_review_history
FOR SELECT TO authenticated
USING (
    private.is_school_admin(school_id)
    OR EXISTS (
        SELECT 1
        FROM public.school_memberships m
        WHERE m.school_id = report_review_history.school_id
          AND m.user_id = (SELECT auth.uid())
          AND m.status = 'active'
          AND m.role = 'head_teacher'
    )
);

REVOKE ALL ON public.report_review_history
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON public.report_review_history
TO authenticated;

-- ============================================
-- 3. REVIEW REPORT CARD
-- ============================================

CREATE OR REPLACE FUNCTION public.review_student_report(
    p_school_id UUID,
    p_report_card_id UUID,
    p_comment TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_status TEXT;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.school_memberships m
        WHERE m.school_id = p_school_id
          AND m.user_id = v_actor
          AND m.status = 'active'
          AND m.role IN (
              'owner',
              'school_admin',
              'head_teacher'
          )
    ) THEN
        RAISE EXCEPTION 'You are not authorized to review reports.';
    END IF;

    SELECT rc.status
    INTO v_status
    FROM public.report_cards rc
    WHERE rc.id = p_report_card_id
      AND rc.school_id = p_school_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Report card not found.';
    END IF;

    IF v_status <> 'draft' THEN
        RAISE EXCEPTION 'Only draft reports can be reviewed.';
    END IF;

    UPDATE public.report_cards
    SET status = 'reviewed',
        head_teacher_comment = p_comment,
        reviewed_by = v_actor,
        reviewed_at = now(),
        updated_at = now()
    WHERE id = p_report_card_id
      AND school_id = p_school_id;

    INSERT INTO public.report_review_history (
        school_id,
        report_card_id,
        action,
        comment,
        performed_by
    )
    VALUES (
        p_school_id,
        p_report_card_id,
        'reviewed',
        p_comment,
        v_actor
    );

    RETURN p_report_card_id;
END;
$$;

-- ============================================
-- 4. PUBLISH REPORT CARD
-- ============================================

CREATE OR REPLACE FUNCTION public.publish_student_report(
    p_school_id UUID,
    p_report_card_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor UUID;
    v_status TEXT;
BEGIN
    v_actor := auth.uid();

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.school_memberships m
        WHERE m.school_id = p_school_id
          AND m.user_id = v_actor
          AND m.status = 'active'
          AND m.role IN ('owner', 'school_admin')
    ) THEN
        RAISE EXCEPTION 'Only school owners and administrators can publish reports.';
    END IF;

    SELECT rc.status
    INTO v_status
    FROM public.report_cards rc
    WHERE rc.id = p_report_card_id
      AND rc.school_id = p_school_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Report card not found.';
    END IF;

    IF v_status <> 'reviewed' THEN
        RAISE EXCEPTION 'Only reviewed reports can be published.';
    END IF;

    UPDATE public.report_cards
    SET status = 'published',
        published_by = v_actor,
        published_at = now(),
        updated_at = now()
    WHERE id = p_report_card_id
      AND school_id = p_school_id;

    INSERT INTO public.report_publication_history (
        school_id,
        report_card_id,
        action,
        performed_by,
        notes
    )
    VALUES (
        p_school_id,
        p_report_card_id,
        'published',
        v_actor,
        'Report published after review.'
    );

    RETURN p_report_card_id;
END;
$$;

-- ============================================
-- 5. PROTECT PUBLISHED REPORTS
-- ============================================

CREATE OR REPLACE FUNCTION public.protect_published_report_card()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF OLD.status = 'published' THEN
        RAISE EXCEPTION
            'Published reports cannot be directly modified.';
    END IF;

    IF OLD.status = 'reviewed'
       AND NEW.status NOT IN ('reviewed', 'published') THEN
        RAISE EXCEPTION
            'Reviewed reports must be published through the authorized workflow.';
    END IF;

    IF OLD.status = 'draft'
       AND NEW.status NOT IN ('draft', 'reviewed') THEN
        RAISE EXCEPTION
            'Invalid report status transition.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_published_report_card_trigger
ON public.report_cards;

CREATE TRIGGER protect_published_report_card_trigger
BEFORE UPDATE ON public.report_cards
FOR EACH ROW
EXECUTE FUNCTION public.protect_published_report_card();

-- ============================================
-- 6. FUNCTION PERMISSIONS
-- ============================================

REVOKE ALL ON FUNCTION
public.review_student_report(UUID, UUID, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.review_student_report(UUID, UUID, TEXT)
TO authenticated;

REVOKE ALL ON FUNCTION
public.publish_student_report(UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.publish_student_report(UUID, UUID)
TO authenticated;

REVOKE ALL ON FUNCTION
public.protect_published_report_card()
FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.report_review_history
IS 'Immutable record of report card review actions.';

COMMENT ON FUNCTION public.review_student_report(UUID, UUID, TEXT)
IS 'Allows authorized school leadership to review draft student reports.';

COMMENT ON FUNCTION public.publish_student_report(UUID, UUID)
IS 'Allows school owners and administrators to publish reviewed student reports.';

COMMIT;
      
