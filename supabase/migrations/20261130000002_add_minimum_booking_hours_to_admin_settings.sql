-- ==============================================================================
-- MIGRATION: Add minimum_booking_hours to public.admin_settings
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS minimum_booking_hours INTEGER NOT NULL DEFAULT 1;

DO $$ BEGIN
  ALTER TABLE public.admin_settings
    ADD CONSTRAINT admin_settings_minimum_booking_hours_check
      CHECK (minimum_booking_hours >= 1);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN public.admin_settings.minimum_booking_hours IS
  'Minimum number of hours required per booking/slot. Defaults to 1.';
