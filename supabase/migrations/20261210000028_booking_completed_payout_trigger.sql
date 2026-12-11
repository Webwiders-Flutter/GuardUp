-- ==============================================================================
-- MIGRATION: Credit provider (company or bodyguard) wallet when a booking
--            transitions to COMPLETED.
--
-- Payout amount = bookings.total_amount - bookings.platform_commission_amount.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.handle_booking_completed_payout()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_payout_amount NUMERIC(12, 2);
  v_booking_number TEXT;
  v_recipient_ids UUID[] := '{}';
  v_recipient_count INTEGER := 0;
  v_share_amount NUMERIC(12, 2);
  v_recipient_id UUID;
BEGIN
  IF NEW.status <> 'COMPLETED'::public.booking_status
     OR OLD.status IS NOT DISTINCT FROM 'COMPLETED'::public.booking_status THEN
    RETURN NEW;
  END IF;

  v_payout_amount := GREATEST(
    ROUND(NEW.total_amount - COALESCE(NEW.platform_commission_amount, 0), 2),
    0
  );

  IF v_payout_amount <= 0 THEN
    RETURN NEW;
  END IF;

  v_booking_number := COALESCE(NULLIF(btrim(NEW.booking_number), ''), NEW.id::text);

  IF NEW.company_id IS NOT NULL THEN
    SELECT ARRAY_AGG(c.user_id)
    INTO v_recipient_ids
    FROM public.companies c
    WHERE c.id = NEW.company_id
      AND c.user_id IS NOT NULL;
  ELSE
    SELECT ARRAY_AGG(DISTINCT b.user_id)
    INTO v_recipient_ids
    FROM public.bodyguards b
    WHERE b.id = ANY(NEW.bodyguard_ids)
      AND b.user_id IS NOT NULL;
  END IF;

  v_recipient_ids := COALESCE(v_recipient_ids, '{}');
  v_recipient_count := COALESCE(array_length(v_recipient_ids, 1), 0);

  IF v_recipient_count = 0 THEN
    RETURN NEW;
  END IF;

  v_share_amount := ROUND(v_payout_amount / v_recipient_count, 2);
  IF v_share_amount <= 0 THEN
    RETURN NEW;
  END IF;

  FOREACH v_recipient_id IN ARRAY v_recipient_ids LOOP
    INSERT INTO public.transactions (
      user_id,
      amount,
      type,
      status,
      title,
      reference_id,
      reference_type,
      gateway
    )
    SELECT
      v_recipient_id,
      v_share_amount,
      'credit'::public.transaction_type,
      'completed'::public.transaction_status,
      'Booking ' || v_booking_number || ' earnings',
      NEW.id,
      'booking'::public.transaction_reference_type,
      'wallet'
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.transactions t
      WHERE t.user_id = v_recipient_id
        AND t.reference_type = 'booking'::public.transaction_reference_type
        AND t.reference_id = NEW.id
        AND t.type = 'credit'::public.transaction_type
    );
  END LOOP;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_booking_completed_payout()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_bookings_completed_payout ON public.bookings;
CREATE TRIGGER trg_bookings_completed_payout
  AFTER UPDATE OF status ON public.bookings
  FOR EACH ROW
  WHEN (
    NEW.status = 'COMPLETED'::public.booking_status
    AND OLD.status IS DISTINCT FROM 'COMPLETED'::public.booking_status
  )
  EXECUTE FUNCTION public.handle_booking_completed_payout();
