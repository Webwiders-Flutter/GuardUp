-- ==============================================================================
-- MIGRATION: Only a PENDING booking can be confirmed
--
-- A screen that is out of date could still offer Accept on a booking that was
-- rejected (by a block or a slot conflict), cancelled or expired, and revive it.
-- See documentation/bookings.md.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.enforce_booking_confirmation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  -- Raised as P0001, so the app shows this message.
  RAISE EXCEPTION 'This booking is no longer pending and cannot be accepted. Please refresh.';
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_confirm_only_pending ON public.bookings;
CREATE TRIGGER trg_bookings_confirm_only_pending
BEFORE UPDATE OF status ON public.bookings
FOR EACH ROW
WHEN (
  NEW.status = 'CONFIRMED'::public.booking_status
  AND OLD.status NOT IN (
    'PENDING'::public.booking_status,
    'CONFIRMED'::public.booking_status
  )
)
EXECUTE FUNCTION public.enforce_booking_confirmation();

REVOKE EXECUTE ON FUNCTION public.enforce_booking_confirmation()
  FROM PUBLIC, anon, authenticated;
