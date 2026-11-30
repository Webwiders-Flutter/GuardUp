-- ==============================================================================
-- MIGRATION: Add default_start_hour and default_end_hour to public.admin_settings
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS default_start_hour INTEGER NOT NULL DEFAULT 10,
  ADD COLUMN IF NOT EXISTS default_end_hour INTEGER NOT NULL DEFAULT 19;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_default_start_hour_check
      CHECK (default_start_hour >= 0 AND default_start_hour <= 23);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_default_end_hour_check
      CHECK (default_end_hour >= 1 AND default_end_hour <= 24);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_default_hours_order_check
      CHECK (default_end_hour > default_start_hour);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.default_start_hour IS
  'Default shift start hour (0-23) when a bodyguard has no explicit availability configured. Defaults to 10.';

COMMENT ON COLUMN public.admin_settings.default_end_hour IS
  'Default shift end hour (1-24) when a bodyguard has no explicit availability configured. Defaults to 19.';
