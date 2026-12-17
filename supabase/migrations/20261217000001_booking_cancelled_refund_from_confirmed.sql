-- ==============================================================================
-- MIGRATION: Trigger refund-booking Edge Function when any PENDING or CONFIRMED
--            booking is cancelled (in addition to PENDING -> REJECTED).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.handle_booking_rejected_refund()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF (
    OLD.status = 'PENDING'::public.booking_status
    AND NEW.status = 'REJECTED'::public.booking_status
  ) OR (
    OLD.status IN (
      'PENDING'::public.booking_status,
      'CONFIRMED'::public.booking_status
    )
    AND NEW.status = 'CANCELLED'::public.booking_status
  ) THEN
    PERFORM public.invoke_edge_function(
      'refund-booking',
      jsonb_build_object('booking_id', NEW.id)
    );
  END IF;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_booking_rejected_refund()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_bookings_rejected_refund ON public.bookings;
CREATE TRIGGER trg_bookings_rejected_refund
  AFTER UPDATE OF status ON public.bookings
  FOR EACH ROW
  WHEN (
    (
      OLD.status = 'PENDING'::public.booking_status
      AND NEW.status = 'REJECTED'::public.booking_status
    ) OR (
      OLD.status IN (
        'PENDING'::public.booking_status,
        'CONFIRMED'::public.booking_status
      )
      AND NEW.status = 'CANCELLED'::public.booking_status
    )
  )
  EXECUTE FUNCTION public.handle_booking_rejected_refund();
