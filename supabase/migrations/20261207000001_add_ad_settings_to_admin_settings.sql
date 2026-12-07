-- =============================================================================
-- MIGRATION: Add ad_fee and ad_duration_days to public.admin_settings
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS ad_fee NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS ad_duration_days INTEGER NOT NULL DEFAULT 7;

ALTER TABLE public.admin_settings
  DROP CONSTRAINT IF EXISTS admin_settings_ad_fee_check,
  DROP CONSTRAINT IF EXISTS admin_settings_ad_duration_days_check;

ALTER TABLE public.admin_settings
  ADD CONSTRAINT admin_settings_ad_fee_check CHECK (ad_fee >= 0),
  ADD CONSTRAINT admin_settings_ad_duration_days_check CHECK (ad_duration_days >= 1);

COMMENT ON COLUMN public.admin_settings.ad_fee IS
  'Fee a company pays for one promotion (ad).';
COMMENT ON COLUMN public.admin_settings.ad_duration_days IS
  'Number of days one promotion (ad) runs, counting the start date.';

NOTIFY pgrst, 'reload schema';
