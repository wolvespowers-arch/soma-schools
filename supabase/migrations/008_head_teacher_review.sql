
/* =========================================
   SOMA SCHOOLS
   MIGRATION 008 — HEAD TEACHER REVIEW
   ========================================= */

BEGIN;

CREATE OR REPLACE FUNCTION public.review_report_card(
  p_report_card_id uuid,
  p_comment text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_school_id uuid;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT rc.school_id
  INTO v_school_id
  FROM public.report_cards AS rc
  WHERE rc.id = p_report_card_id;

  IF v_school_id IS NULL THEN
    RAISE EXCEPTION 'Report card not found.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.school_memberships AS m
    WHERE m.school_id = v_school_id
      AND m.user_id = (SELECT auth.uid())
      AND m.status = 'active'
      AND m.role = 'head_teacher'
  ) THEN
    RAISE EXCEPTION 'Only an active head teacher can review this report.';
  END IF;

  UPDATE public.report_cards
  SET
    head_teacher_comment = NULLIF(
      pg_catalog.btrim(p_comment),
      ''
    ),
    updated_at = pg_catalog.now()
  WHERE id = p_report_card_id
    AND school_id = v_school_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.review_report_card(uuid, text)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.review_report_card(uuid, text)
TO authenticated;

COMMIT;
