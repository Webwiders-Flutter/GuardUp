-- ==============================================================================
-- MIGRATION: Withdrawal request limits on public.admin_settings
--
--   min_withdraw_amount             Smallest amount one withdrawal can ask for.
--   max_withdraw_amount             Largest amount one withdrawal can ask for.
--   max_pending_withdraw_requests   Withdrawal requests a user can have open
--                                   (not yet paid or rejected) at one time.
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS min_withdraw_amount NUMERIC(12, 2) NOT NULL DEFAULT 10,
  ADD COLUMN IF NOT EXISTS max_withdraw_amount NUMERIC(12, 2) NOT NULL DEFAULT 5000,
  ADD COLUMN IF NOT EXISTS max_pending_withdraw_requests INTEGER NOT NULL DEFAULT 1;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_withdraw_amounts_check
      CHECK (min_withdraw_amount >= 0 AND max_withdraw_amount >= min_withdraw_amount);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_max_pending_withdraw_requests_check
      CHECK (max_pending_withdraw_requests >= 1);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.min_withdraw_amount IS
  'Smallest amount a single withdrawal request can ask for. Defaults to 10.';
COMMENT ON COLUMN public.admin_settings.max_withdraw_amount IS
  'Largest amount a single withdrawal request can ask for. Defaults to 5000.';
COMMENT ON COLUMN public.admin_settings.max_pending_withdraw_requests IS
  'Withdrawal requests one user can have open at the same time. Defaults to 1.';
