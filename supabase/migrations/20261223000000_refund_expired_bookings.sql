-- ==============================================================================
-- MIGRATION: Refund a paid booking that expires
--
-- A PENDING booking is already paid. When the provider does not answer before
-- it starts, the hourly job sets it to EXPIRED, but the refund trigger covered
-- only REJECTED and CANCELLED, so the customer never got the money back.
--
-- Same function and trigger as 20261217000001, plus PENDING -> EXPIRED. The
-- refund-booking Edge Function accepts EXPIRED too: deploy it with this
-- migration. It refunds a booking once, however often it is called.
--
-- Bookings that expired before this migration are not touched. To find them:
--   SELECT b.id, b.booking_number, b.total_amount, b.updated_at
--   FROM public.bookings b
--   WHERE b.status = 'EXPIRED'
--     AND EXISTS (SELECT 1 FROM public.transactions t
--                 WHERE t.reference_type = 'booking' AND t.reference_id = b.id
--                   AND t.reason = 'booking_payment' AND t.status = 'completed')
--     AND NOT EXISTS (SELECT 1 FROM public.transactions t
--                     WHERE t.reference_type = 'booking' AND t.reference_id = b.id
--                       AND t.reason = 'booking_refund');
--
-- Full write-up: documentation/bookings.md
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
    AND NEW.status IN (
      'REJECTED'::public.booking_status,
      'EXPIRED'::public.booking_status
    )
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
      AND NEW.status IN (
        'REJECTED'::public.booking_status,
        'EXPIRED'::public.booking_status
      )
    ) OR (
      OLD.status IN (
        'PENDING'::public.booking_status,
        'CONFIRMED'::public.booking_status
      )
      AND NEW.status = 'CANCELLED'::public.booking_status
    )
  )
  EXECUTE FUNCTION public.handle_booking_rejected_refund();
