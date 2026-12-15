-- ==============================================================================
-- MIGRATION: Add max_booking_days to public.admin_settings
--
-- The longest stretch a customer can book, from the start date to the end date
-- (it was fixed at 90 days in the app).
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS max_booking_days INTEGER NOT NULL DEFAULT 90;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_max_booking_days_check
      CHECK (max_booking_days >= 1);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.max_booking_days IS
  'Most days one booking can cover, counting the first and the last. Defaults to 90.';
