
-- ============================================
-- SOMA SCHOOLS
-- MIGRATION 010: STAFF HANDOVER HISTORY
-- ============================================

CREATE TABLE IF NOT EXISTS public.staff_handovers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  school_id UUID NOT NULL
    REFERENCES public.schools(id) ON DELETE RESTRICT,

  departing_user_id UUID NOT NULL
    REFERENCES auth.users(id) ON DELETE RESTRICT,

  replacement_user_id UUID
    REFERENCES auth.users(id) ON DELETE RESTRICT,

  departing_role TEXT NOT NULL
    CHECK (
      departing_role IN (
        'teacher',
        'head_teacher',
        'school_admin',
        'owner'
      )
    ),

  replacement_role TEXT
    CHECK (
      replacement_role IN (
        'teacher',
        'head_teacher',
        'school_admin',
        'owner'
      )
    ),

  handover_type TEXT NOT NULL
    CHECK (
      handover_type IN (
        'transfer_and_deactivate',
        'deactivate_only',
        'role_replacement',
        'ownership_transfer'
      )
    ),

  reason TEXT,

  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (
      status IN (
        'pending',
        'completed',
        'cancelled'
      )
    ),

  performed_by UUID NOT NULL
    REFERENCES auth.users(id) ON DELETE RESTRICT,

  completed_at TIMESTAMPTZ,

  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT valid_replacement
    CHECK (
      replacement_user_id IS NULL
      OR replacement_user_id <> departing_user_id
    ),

  CONSTRAINT completed_handover_has_date
    CHECK (
      status <> 'completed'
      OR completed_at IS NOT NULL
    )
);

CREATE INDEX IF NOT EXISTS
  idx_staff_handovers_school
ON public.staff_handovers(school_id);

CREATE INDEX IF NOT EXISTS
  idx_staff_handovers_departing
ON public.staff_handovers(departing_user_id);

CREATE INDEX IF NOT EXISTS
  idx_staff_handovers_replacement
ON public.staff_handovers(replacement_user_id);

ALTER TABLE public.staff_handovers
ENABLE ROW LEVEL SECURITY;

CREATE POLICY "School administrators view staff handovers"
ON public.staff_handovers
FOR SELECT
TO authenticated
USING (
  private.is_school_admin(school_id)
);

CREATE POLICY "School administrators create staff handovers"
ON public.staff_handovers
FOR INSERT
TO authenticated
WITH CHECK (
  private.is_school_admin(school_id)
  AND performed_by = (SELECT auth.uid())
);
