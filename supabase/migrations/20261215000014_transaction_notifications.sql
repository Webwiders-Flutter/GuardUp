-- ==============================================================================
-- MIGRATION: Every transaction notifies the party it belongs to
--
-- A row in public.transactions always belongs to one user (user_id): the
-- customer who paid, the guard / company who earned, the admin who was credited
-- or debited. Whoever creates it (webhook, refund function, payout trigger,
-- membership trigger), the database tells that user in the same moment:
--
--   booking_payment      debit   customer   "Payment successful"
--   booking_refund       credit  customer   "Refund issued"
--   booking_payout       credit  guard/co.  "Booking earnings received"
--   booking_commission   credit  admin      "Commission earned"
--   booking_commission   debit   admin      "Membership discount absorbed"
--   membership_payment   debit   customer   "Membership purchased"
--   membership_payment   credit  admin      "Membership payment received"
--   promotion_payment    debit   company    "Advertisement payment successful"
--   promotion_payment    credit  admin      "Advertisement fee received"
--   registration_payment debit   guard/co.  "Registration fee paid"
--   registration_payment credit  admin      "Registration fee received"
--   withdrawal           debit   guard/co.  requested / completed / failed
--   promotion_refund     credit  company    "Advertisement refund"
--   other                any                generic
--
-- The notification row fires the push through the existing trigger on
-- public.notifications. A notification failure never blocks the money: errors
-- are logged as warnings. Full write-up: documentation/transaction_notifications.md
-- ==============================================================================

-- "$12.50" for usd, "EUR 12.50" for anything else.
CREATE OR REPLACE FUNCTION public.format_transaction_amount(
  p_amount numeric,
  p_currency text
)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT CASE
    WHEN lower(COALESCE(p_currency, 'usd')) = 'usd' THEN '$'
    ELSE upper(p_currency) || ' '
  END || to_char(p_amount, 'FM999,999,990.00');
$$;

CREATE OR REPLACE FUNCTION public.notify_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_amount text := public.format_transaction_amount(NEW.amount, NEW.currency);
  v_is_credit boolean := NEW.type = 'credit'::public.transaction_type;
  v_booking_no text;
  v_plan text;
  v_party text;
  v_title text;
  v_body text;
BEGIN
  -- Only on creation, or when a pending one is settled.
  IF TG_OP = 'UPDATE' AND NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  BEGIN
    -- Who or what it is about.
    IF NEW.reference_type = 'booking'::public.transaction_reference_type
       AND NEW.reference_id IS NOT NULL THEN
      SELECT COALESCE(NULLIF(btrim(b.booking_number), ''), b.id::text)
      INTO v_booking_no
      FROM public.bookings b
      WHERE b.id = NEW.reference_id;
    END IF;

    IF NEW.reason = 'membership_payment'::public.transaction_reason
       AND NEW.reference_id IS NOT NULL THEN
      SELECT COALESCE(NULLIF(btrim(m.plan_snapshot ->> 'name'), ''), 'membership'),
             COALESCE(NULLIF(btrim(u.name), ''), 'a customer')
      INTO v_plan, v_party
      FROM public.user_memberships m
      JOIN public.users u ON u.id = m.user_id
      WHERE m.id = NEW.reference_id;
    ELSIF NEW.reason IN (
      'promotion_payment'::public.transaction_reason,
      'registration_payment'::public.transaction_reason
    ) AND NEW.reference_id IS NOT NULL THEN
      -- reference_id is the paying user.
      SELECT COALESCE(
               NULLIF(btrim(c.company_name), ''),
               NULLIF(btrim(u.name), ''),
               'a user'
             )
      INTO v_party
      FROM public.users u
      LEFT JOIN public.companies c ON c.user_id = u.id
      WHERE u.id = NEW.reference_id;
    END IF;

    v_booking_no := COALESCE(v_booking_no, '');
    v_plan := COALESCE(v_plan, 'membership');
    v_party := COALESCE(v_party, 'a user');

    -- A pending or failed transaction is reported as such, whatever the reason.
    IF NEW.status = 'pending'::public.transaction_status THEN
      v_title := 'Transaction pending';
      v_body := v_amount || ' is pending: ' || NEW.title || '.';
    ELSIF NEW.status = 'failed'::public.transaction_status THEN
      v_title := 'Transaction failed';
      v_body := v_amount || ' could not be processed: ' || NEW.title || '.';
    ELSE
      CASE NEW.reason
        WHEN 'booking_payment'::public.transaction_reason THEN
          v_title := 'Payment successful';
          v_body := v_amount || ' was paid for booking ' || v_booking_no || '.';
        WHEN 'booking_refund'::public.transaction_reason THEN
          v_title := 'Refund issued';
          v_body := v_amount || ' was refunded for booking ' || v_booking_no || '.';
        WHEN 'booking_payout'::public.transaction_reason THEN
          v_title := 'Booking earnings received';
          v_body := v_amount || ' was credited to your wallet for booking '
            || v_booking_no || '.';
        WHEN 'booking_commission'::public.transaction_reason THEN
          IF v_is_credit THEN
            v_title := 'Commission earned';
            v_body := v_amount || ' commission was credited for booking '
              || v_booking_no || '.';
          ELSE
            v_title := 'Membership discount absorbed';
            v_body := v_amount || ' was debited for booking ' || v_booking_no
              || ': the membership discount was more than the commission.';
          END IF;
        WHEN 'membership_payment'::public.transaction_reason THEN
          IF v_is_credit THEN
            v_title := 'Membership payment received';
            v_body := v_amount || ' was received from ' || v_party
              || ' for the ' || v_plan || ' membership.';
          ELSE
            v_title := 'Membership purchased';
            v_body := v_amount || ' was deducted for your ' || v_plan
              || ' membership.';
          END IF;
        WHEN 'promotion_payment'::public.transaction_reason THEN
          IF v_is_credit THEN
            v_title := 'Advertisement fee received';
            v_body := v_amount || ' advertisement fee was received from '
              || v_party || '.';
          ELSE
            v_title := 'Advertisement payment successful';
            v_body := v_amount || ' was deducted for your advertisement.';
          END IF;
        WHEN 'promotion_refund'::public.transaction_reason THEN
          v_title := 'Advertisement refund';
          v_body := v_amount || ' was refunded for your advertisement.';
        WHEN 'registration_payment'::public.transaction_reason THEN
          IF v_is_credit THEN
            v_title := 'Registration fee received';
            v_body := v_amount || ' registration fee was received from '
              || v_party || '.';
          ELSE
            v_title := 'Registration fee paid';
            v_body := v_amount || ' was deducted as your registration fee.';
          END IF;
        WHEN 'withdrawal'::public.transaction_reason THEN
          v_title := 'Withdrawal completed';
          v_body := v_amount || ' was withdrawn from your wallet.';
        ELSE
          v_title := CASE WHEN v_is_credit THEN 'Amount credited' ELSE 'Amount debited' END;
          v_body := v_amount || ' was ' || CASE WHEN v_is_credit THEN 'credited' ELSE 'debited' END
            || ': ' || NEW.title || '.';
      END CASE;
    END IF;

    -- Only users the notifications table knows (it references public.users).
    IF EXISTS (SELECT 1 FROM public.users u WHERE u.id = NEW.user_id) THEN
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (
        NEW.user_id,
        'TRANSACTION'::public.notification_type,
        v_title,
        v_body,
        jsonb_strip_nulls(jsonb_build_object(
          'event', 'TRANSACTION_' || upper(NEW.status::text),
          'transaction_id', NEW.id,
          'transaction_type', NEW.type,
          'reason', NEW.reason,
          'amount', NEW.amount,
          'currency', NEW.currency,
          'reference_type', NEW.reference_type,
          'reference_id', NEW.reference_id,
          'booking_id', CASE
            WHEN NEW.reference_type = 'booking'::public.transaction_reference_type
              THEN NEW.reference_id
          END
        ))
      );
    END IF;
  EXCEPTION WHEN OTHERS THEN
    -- Never block the money for a notification.
    RAISE WARNING 'Transaction notification failed for transaction %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_transaction() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_transactions_notify ON public.transactions;
CREATE TRIGGER trg_transactions_notify
AFTER INSERT OR UPDATE OF status ON public.transactions
FOR EACH ROW
EXECUTE FUNCTION public.notify_transaction();

NOTIFY pgrst, 'reload schema';
