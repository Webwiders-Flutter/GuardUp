-- ==============================================================================
-- MIGRATION: Create public.user_memberships
--
-- A membership a user bought: which plan, what they paid, the period it covers
-- and a frozen copy (snapshot) of the plan as it was at purchase time, so later
-- edits or deletion of the plan never change what the user bought.
--
-- 1. Table + constraints + indexes
-- 2. Trigger: updated_at
-- 3. RLS: users read their own memberships, admins have full access.
--    There is no client INSERT/UPDATE policy: memberships are created by trusted
--    server code (payment flow) with the service role.
-- ==============================================================================

-- 1. Table ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_memberships (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  -- Kept NULL if the plan is deleted later; plan_snapshot still describes it.
  plan_id uuid NULL,
  -- Amount the user paid for this membership.
  amount numeric(12, 2) NOT NULL,
  start_date timestamp with time zone NOT NULL,
  end_date timestamp with time zone NOT NULL,
  -- Full copy of the membership_plans row at purchase time
  -- (name, benefits, prices, discount, discount_type, discount_upto, ...).
  plan_snapshot jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),

  CONSTRAINT user_memberships_pkey PRIMARY KEY (id),
  CONSTRAINT user_memberships_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES public.users (id) ON DELETE CASCADE,
  CONSTRAINT user_memberships_plan_id_fkey
    FOREIGN KEY (plan_id) REFERENCES public.membership_plans (id) ON DELETE SET NULL,
  CONSTRAINT user_memberships_amount_check CHECK (amount >= 0),
  CONSTRAINT user_memberships_period_check CHECK (end_date > start_date),
  CONSTRAINT user_memberships_plan_snapshot_object
    CHECK (jsonb_typeof(plan_snapshot) = 'object')
) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_user_memberships_user_id_end_date
  ON public.user_memberships USING btree (user_id, end_date DESC) TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_user_memberships_plan_id
  ON public.user_memberships USING btree (plan_id) TABLESPACE pg_default;

COMMENT ON TABLE public.user_memberships IS
  'Memberships bought by users, with a snapshot of the plan at purchase time.';
COMMENT ON COLUMN public.user_memberships.plan_snapshot IS
  'Copy of the membership_plans row when bought. Use it, not the live plan, for the discount of this membership.';

-- 2. Trigger -------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_user_memberships_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS set_user_memberships_updated_at ON public.user_memberships;
CREATE TRIGGER set_user_memberships_updated_at
BEFORE UPDATE ON public.user_memberships
FOR EACH ROW
EXECUTE FUNCTION public.handle_user_memberships_updated_at();

-- 3. Row Level Security --------------------------------------------------------
ALTER TABLE public.user_memberships ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own memberships" ON public.user_memberships;
DROP POLICY IF EXISTS "Admins have full access to user memberships" ON public.user_memberships;

CREATE POLICY "Users can view their own memberships"
  ON public.user_memberships
  FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE POLICY "Admins have full access to user memberships"
  ON public.user_memberships
  FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());
