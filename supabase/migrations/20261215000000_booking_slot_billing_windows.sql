-- =============================================================================
-- MIGRATION: Store how the hours of a booking slot were counted
--
-- A booking runs from a start to an end, and each guard is charged only for the
-- hours their weekly availability covers in it (documentation/bookings.md).
-- billing_windows keeps that calculation with the slot, so the booking details
-- can show it later even if the guard changes their availability.
--
-- booking_slots.hours stays the billed hours (the sum of the windows, rounded
-- up to a whole hour).
-- =============================================================================

ALTER TABLE public.booking_slots
  ADD COLUMN IF NOT EXISTS billing_windows JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.booking_slots
  DROP CONSTRAINT IF EXISTS booking_slots_billing_windows_is_array;
ALTER TABLE public.booking_slots
  ADD CONSTRAINT booking_slots_billing_windows_is_array
    CHECK (jsonb_typeof(billing_windows) = 'array');

COMMENT ON COLUMN public.booking_slots.billing_windows IS
  'The working windows of the guard inside the slot that were charged: [{"start": "2026-12-14T10:00:00.000", "end": "2026-12-14T18:00:00.000", "minutes": 480}, ...] in the booking location''s wall clock time. Empty for bookings made before this column existed.';
