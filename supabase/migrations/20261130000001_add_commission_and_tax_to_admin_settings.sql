-- ==============================================================================
-- MIGRATION: Add admin_commission_percentage and tax_percentage to public.admin_settings
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS admin_commission_percentage NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS tax_percentage NUMERIC(5, 2) NOT NULL DEFAULT 0.00;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_admin_commission_percentage_check
      CHECK (admin_commission_percentage >= 0 AND admin_commission_percentage <= 100);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_tax_percentage_check
      CHECK (tax_percentage >= 0 AND tax_percentage <= 100);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.admin_commission_percentage IS
  'Platform/admin commission percentage (0-100) applied to bookings. Defaults to 0.';

COMMENT ON COLUMN public.admin_settings.tax_percentage IS
  'Default tax percentage (0-100) applied to bookings. Defaults to 0.';
