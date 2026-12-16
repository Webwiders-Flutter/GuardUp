-- ==============================================================================
-- MIGRATION: Correct booking payout + admin net commission.
--
--   * Provider payout = subtotal_amount - platform_commission_amount
--     (= total_amount - tax_amount + discount_amount - commission).
--     The previous version forgot to subtract tax_amount, so the provider was
--     credited the customer's tax.
--   * The platform absorbs the membership discount. Admin net for a booking is
--       net = platform_commission_amount - discount_amount
--     net > 0 -> admin CREDIT (booking_commission)
--     net < 0 -> admin DEBIT  (booking_commission) of |net|
--     net = 0 -> no admin transaction
--   * get_admin_total_earnings() subtracts those booking debits.
-- Existing bookings keep their stored amounts; only the COMPLETED credit changes.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.handle_booking_completed_payout()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_payout_amount NUMERIC(12, 2);
  v_commission_amount NUMERIC(12, 2);
  v_admin_net NUMERIC(12, 2);
  v_booking_number TEXT;
  v_recipient_ids UUID[] := '{}';
  v_recipient_count INTEGER := 0;
  v_share_amount NUMERIC(12, 2);
  v_recipient_id UUID;
  v_admin_id UUID;
BEGIN
  IF NEW.status <> 'COMPLETED'::public.booking_status
     OR OLD.status IS NOT DISTINCT FROM 'COMPLETED'::public.booking_status THEN
    RETURN NEW;
  END IF;

  v_commission_amount := GREATEST(
    ROUND(COALESCE(NEW.platform_commission_amount, 0), 2),
    0
  );
  -- Tax is never part of the provider's earnings.
  v_payout_amount := GREATEST(
    ROUND(
      NEW.total_amount
        - COALESCE(NEW.tax_amount, 0)
        + COALESCE(NEW.discount_amount, 0)
        - v_commission_amount,
      2
    ),
    0
  );
  -- The platform funds the discount out of its commission.
  v_admin_net := ROUND(v_commission_amount - COALESCE(NEW.discount_amount, 0), 2);
  v_booking_number := COALESCE(NULLIF(btrim(NEW.booking_number), ''), NEW.id::text);

  -- 1. Credit provider (company or bodyguard)
  IF v_payout_amount > 0 THEN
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

    IF v_recipient_count > 0 THEN
      v_share_amount := ROUND(v_payout_amount / v_recipient_count, 2);
      IF v_share_amount > 0 THEN
        FOREACH v_recipient_id IN ARRAY v_recipient_ids LOOP
          INSERT INTO public.transactions (
            user_id, amount, type, status, reason, title,
            reference_id, reference_type, gateway
          )
          SELECT
            v_recipient_id,
            v_share_amount,
            'credit'::public.transaction_type,
            'completed'::public.transaction_status,
            'booking_payout'::public.transaction_reason,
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
      END IF;
    END IF;
  END IF;

  -- 2. Admin: net commission after the absorbed discount (credit / debit / nothing)
  IF v_admin_net <> 0 THEN
    SELECT u.id
    INTO v_admin_id
    FROM public.users u
    WHERE u.role = 'ADMIN'
      AND u.status <> 'DELETED'
    ORDER BY u.created_at ASC
    LIMIT 1;

    IF v_admin_id IS NOT NULL THEN
      INSERT INTO public.transactions (
        user_id, amount, type, status, reason, title,
        reference_id, reference_type, gateway
      )
      SELECT
        v_admin_id,
        ABS(v_admin_net),
        CASE WHEN v_admin_net > 0
          THEN 'credit'::public.transaction_type
          ELSE 'debit'::public.transaction_type
        END,
        'completed'::public.transaction_status,
        'booking_commission'::public.transaction_reason,
        CASE WHEN v_admin_net > 0
          THEN 'Booking ' || v_booking_number || ' commission'
          ELSE 'Booking ' || v_booking_number || ' membership discount'
        END,
        NEW.id,
        'booking'::public.transaction_reference_type,
        'wallet'
      WHERE NOT EXISTS (
        SELECT 1
        FROM public.transactions t
        WHERE t.user_id = v_admin_id
          AND t.reference_type = 'booking'::public.transaction_reference_type
          AND t.reference_id = NEW.id
          AND t.reason = 'booking_commission'::public.transaction_reason
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

-- Total earnings: admin credits, less booking discounts the platform absorbed.
CREATE OR REPLACE FUNCTION public.get_admin_total_earnings()
RETURNS NUMERIC(12, 2)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(SUM(
    CASE
      WHEN t.type = 'credit'::public.transaction_type THEN t.amount
      WHEN t.type = 'debit'::public.transaction_type
           AND t.reason = 'booking_commission'::public.transaction_reason
        THEN -t.amount
      ELSE 0
    END
  ), 0.00)::numeric(12, 2)
  FROM public.transactions t
  JOIN public.users u ON u.id = t.user_id
  WHERE public.is_admin()
    AND u.role = 'ADMIN'
    AND t.status = 'completed'::public.transaction_status;
$$;

REVOKE ALL ON FUNCTION public.get_admin_total_earnings() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_admin_total_earnings() TO authenticated;

NOTIFY pgrst, 'reload schema';
