-- =============================================================================
-- MIGRATION: Add minimum_hourly_rate and maximum_hourly_rate to public.admin_settings
-- =============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS minimum_hourly_rate NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS maximum_hourly_rate NUMERIC(10, 2) NOT NULL DEFAULT 0.00;

ALTER TABLE public.admin_settings
  DROP CONSTRAINT IF EXISTS admin_settings_hourly_rate_limits_check;

ALTER TABLE public.admin_settings
  ADD CONSTRAINT admin_settings_hourly_rate_limits_check
    CHECK (
      minimum_hourly_rate >= 0
      AND maximum_hourly_rate >= 0
      AND (maximum_hourly_rate = 0 OR maximum_hourly_rate >= minimum_hourly_rate)
    );

COMMENT ON COLUMN public.admin_settings.minimum_hourly_rate IS
  'Lowest hourly rate a bodyguard profile can be saved with in the app. 0 means no minimum.';
COMMENT ON COLUMN public.admin_settings.maximum_hourly_rate IS
  'Highest hourly rate a bodyguard profile can be saved with in the app. 0 means no maximum.';
