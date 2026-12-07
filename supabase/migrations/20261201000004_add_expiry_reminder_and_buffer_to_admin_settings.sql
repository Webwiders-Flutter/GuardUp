-- ==============================================================================
-- MIGRATION: Add remind_expiry_before and extended_buffer_days to public.admin_settings
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS remind_expiry_before INTEGER NOT NULL DEFAULT 2,
  ADD COLUMN IF NOT EXISTS extended_buffer_days INTEGER NOT NULL DEFAULT 0;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_remind_expiry_before_check
      CHECK (remind_expiry_before >= 0);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_extended_buffer_days_check
      CHECK (extended_buffer_days >= 0);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.remind_expiry_before IS
  'Number of days before document expiry to send a reminder notification. Defaults to 2.';
COMMENT ON COLUMN public.admin_settings.extended_buffer_days IS
  'Number of grace/buffer days after document expiry before restricting access. Defaults to 0.';

NOTIFY pgrst, 'reload schema';
