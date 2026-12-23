-- ==============================================================================
-- MIGRATION: Only the server confirms a payment
--
-- Full write-up: documentation/payments.md
--
-- Until now:
--   * a declined card deleted the booking, so a second card could be charged
--     for a booking that no longer existed;
--   * a customer could set their own booking to PENDING (= paid), a guard or
--     company could move itself to PENDING_APPROVAL (= fee paid) and a company
--     could insert a live ad, all without paying.
--
-- Now one function per kind of payment applies it and records its transactions
-- together. Only the payment webhook (service role) can call them. They take the
-- gateway as a parameter, so another one (in-app purchase) can use them too.
--
-- They return:
--   completed         applied now
--   already_recorded  the same payment was applied before (repeated delivery)
--   refund            it cannot be applied: the caller must give the money back
--                     and then call record_refunded_payment()
--
-- Memberships already worked this way (user_memberships.payment_intent_id).
-- ==============================================================================

-- 1. ADS WAITING FOR THEIR PAYMENT ----------------------------------------------
-- Written by create-payment-intent. The row becomes a promotions row with the
-- same id once it is paid, so an unpaid ad is never in public.promotions.
CREATE TABLE IF NOT EXISTS public.promotion_orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
  title TEXT NOT NULL CHECK (length(btrim(title)) > 0),
  description TEXT,
  banner_url TEXT CHECK (length(btrim(banner_url)) > 0),
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  amount NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (end_date >= start_date)
);

CREATE INDEX IF NOT EXISTS idx_promotion_orders_company_id
  ON public.promotion_orders (company_id);

COMMENT ON TABLE public.promotion_orders IS
  'Company ads waiting for their payment. Server only; see documentation/payments.md.';

-- No policies: only the service role reads or writes it.
ALTER TABLE public.promotion_orders ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.promotion_orders FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.promotion_orders TO service_role;

-- 2. RECORDING A PAYMENT --------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_payment_recorded(p_gateway TEXT, p_gateway_id TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.gateway = p_gateway
      AND t.gateway_id = p_gateway_id
      AND t.type = 'debit'
  );
$$;

-- The payer's debit and, for a fee that goes to the platform, the credit of the
-- first admin account.
CREATE OR REPLACE FUNCTION public.record_payment(
  p_user_id UUID,
  p_amount NUMERIC,
  p_currency TEXT,
  p_reason public.transaction_reason,
  p_title TEXT,
  p_reference_id UUID,
  p_reference_type public.transaction_reference_type,
  p_gateway TEXT,
  p_gateway_id TEXT,
  p_is_platform_fee BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID;
BEGIN
  INSERT INTO public.transactions (
    user_id, amount, currency, type, status, reason, title,
    reference_id, reference_type, gateway, gateway_id
  )
  VALUES (
    p_user_id, p_amount, p_currency, 'debit', 'completed', p_reason, p_title,
    p_reference_id, p_reference_type, p_gateway, p_gateway_id
  );

  IF NOT p_is_platform_fee THEN
    RETURN;
  END IF;

  SELECT u.id INTO v_admin_id
  FROM public.users u
  WHERE u.role = 'ADMIN' AND u.status <> 'DELETED'
  ORDER BY u.created_at
  LIMIT 1;

  IF v_admin_id IS NOT NULL THEN
    INSERT INTO public.transactions (
      user_id, amount, currency, type, status, reason, title,
      reference_id, reference_type, gateway, gateway_id
    )
    VALUES (
      v_admin_id, p_amount, p_currency, 'credit', 'completed', p_reason, p_title,
      p_reference_id, p_reference_type, p_gateway, p_gateway_id
    );
  END IF;
END;
$$;

-- 3. APPLYING A PAYMENT ---------------------------------------------------------
-- Each one locks the row it pays for, so repeated deliveries wait for each other.

-- PAYMENT_PENDING -> PENDING; the provider is notified by the booking trigger.
CREATE OR REPLACE FUNCTION public.complete_booking_payment(
  p_booking_id UUID,
  p_amount NUMERIC,
  p_currency TEXT,
  p_gateway TEXT,
  p_gateway_id TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id FOR UPDATE;

  IF public.is_payment_recorded(p_gateway, p_gateway_id) THEN
    RETURN 'already_recorded';
  END IF;

  -- Deleted, or paid with another payment.
  IF v_booking.id IS NULL OR v_booking.status <> 'PAYMENT_PENDING' THEN
    RETURN 'refund';
  END IF;

  UPDATE public.bookings
  SET status = 'PENDING', updated_at = NOW()
  WHERE id = p_booking_id;

  PERFORM public.record_payment(
    v_booking.customer_id, p_amount, p_currency, 'booking_payment',
    'Booking ' || v_booking.booking_number || ' payment',
    p_booking_id, 'booking', p_gateway, p_gateway_id, false
  );

  RETURN 'completed';
END;
$$;

-- INCOMPLETE -> PENDING_APPROVAL for a guard or company.
CREATE OR REPLACE FUNCTION public.complete_registration_payment(
  p_user_id UUID,
  p_amount NUMERIC,
  p_currency TEXT,
  p_gateway TEXT,
  p_gateway_id TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user public.users%ROWTYPE;
BEGIN
  SELECT * INTO v_user FROM public.users WHERE id = p_user_id FOR UPDATE;

  IF public.is_payment_recorded(p_gateway, p_gateway_id) THEN
    RETURN 'already_recorded';
  END IF;

  IF v_user.id IS NULL
     OR v_user.status = 'DELETED'
     OR v_user.role NOT IN ('GUARD', 'COMPANY')
     -- Paid twice. An account that moved on without a payment keeps this one.
     OR (v_user.status <> 'INCOMPLETE' AND EXISTS (
       SELECT 1 FROM public.transactions t
       WHERE t.user_id = p_user_id
         AND t.reason = 'registration_payment'
         AND t.type = 'debit'
         AND t.status = 'completed'
     ))
  THEN
    RETURN 'refund';
  END IF;

  UPDATE public.users
  SET
    status = CASE WHEN status = 'INCOMPLETE' THEN 'PENDING_APPROVAL' ELSE status END,
    metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object(
      'payment_status', 'PAID',
      'payment_id', p_gateway_id,
      'payment_reference', p_gateway_id,
      'payment_amount', p_amount,
      'payment_currency', upper(p_currency),
      'payment_date', NOW()
    ),
    updated_at = NOW()
  WHERE id = p_user_id;

  PERFORM public.record_payment(
    p_user_id, p_amount, p_currency, 'registration_payment', 'Registration Fee',
    p_user_id, 'registration', p_gateway, p_gateway_id, true
  );

  RETURN 'completed';
END;
$$;

-- promotion_orders row -> live promotions row with the same id.
CREATE OR REPLACE FUNCTION public.complete_promotion_payment(
  p_order_id UUID,
  p_amount NUMERIC,
  p_currency TEXT,
  p_gateway TEXT,
  p_gateway_id TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.promotion_orders%ROWTYPE;
  v_user_id UUID;
BEGIN
  SELECT * INTO v_order FROM public.promotion_orders WHERE id = p_order_id FOR UPDATE;

  IF public.is_payment_recorded(p_gateway, p_gateway_id) THEN
    RETURN 'already_recorded';
  END IF;

  SELECT c.user_id INTO v_user_id FROM public.companies c WHERE c.id = v_order.company_id;

  -- The order was removed, or its company was.
  IF v_order.id IS NULL OR v_user_id IS NULL THEN
    RETURN 'refund';
  END IF;

  BEGIN
    INSERT INTO public.promotions (
      id, company_id, title, description, banner_url, start_date, end_date, amount, status
    )
    VALUES (
      v_order.id, v_order.company_id, v_order.title, v_order.description,
      v_order.banner_url, v_order.start_date, v_order.end_date, p_amount, 'ACTIVE'
    );
  EXCEPTION
    -- enforce_no_overlapping_promotion(): another ad took the dates meanwhile.
    WHEN SQLSTATE '22023' THEN
      RETURN 'refund';
  END;

  PERFORM public.record_payment(
    v_user_id, p_amount, p_currency, 'promotion_payment', 'Advertisement Fee',
    v_order.id, 'promotion', p_gateway, p_gateway_id, true
  );

  DELETE FROM public.promotion_orders WHERE id = p_order_id;

  RETURN 'completed';
END;
$$;

-- 4. A PAYMENT THAT WAS GIVEN BACK ----------------------------------------------
-- Called after the gateway refunded it: the payer sees the charge and the refund.
-- reference_id stays empty: nothing was bought, and refund-booking finds the
-- payment and the refund of a booking by it.
CREATE OR REPLACE FUNCTION public.record_refunded_payment(
  p_user_id UUID,
  p_amount NUMERIC,
  p_currency TEXT,
  p_reference_type public.transaction_reference_type,
  p_title TEXT,
  p_gateway TEXT,
  p_gateway_id TEXT,
  p_refund_id TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- transactions.user_id points to auth.users; a removed account has no ledger.
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = p_user_id) THEN
    RETURN;
  END IF;

  INSERT INTO public.transactions (
    user_id, amount, currency, type, status, reason, title,
    reference_type, gateway, gateway_id
  )
  VALUES
    (
      p_user_id, p_amount, p_currency, 'debit', 'completed',
      CASE p_reference_type
        WHEN 'booking' THEN 'booking_payment'
        WHEN 'registration' THEN 'registration_payment'
        WHEN 'promotion' THEN 'promotion_payment'
        WHEN 'membership' THEN 'membership_payment'
        ELSE 'other'
      END::public.transaction_reason,
      p_title, p_reference_type, p_gateway, p_gateway_id
    ),
    (
      p_user_id, p_amount, p_currency, 'credit', 'completed',
      CASE p_reference_type
        WHEN 'booking' THEN 'booking_refund'
        WHEN 'promotion' THEN 'promotion_refund'
        ELSE 'other'
      END::public.transaction_reason,
      'Refund: ' || p_title, p_reference_type, p_gateway, p_refund_id
    )
  ON CONFLICT DO NOTHING;
END;
$$;

REVOKE EXECUTE ON FUNCTION
  public.is_payment_recorded(TEXT, TEXT),
  public.record_payment(UUID, NUMERIC, TEXT, public.transaction_reason, TEXT, UUID,
    public.transaction_reference_type, TEXT, TEXT, BOOLEAN),
  public.complete_booking_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.complete_registration_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.complete_promotion_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.record_refunded_payment(UUID, NUMERIC, TEXT, public.transaction_reference_type,
    TEXT, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
  public.complete_booking_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.complete_registration_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.complete_promotion_payment(UUID, NUMERIC, TEXT, TEXT, TEXT),
  public.record_refunded_payment(UUID, NUMERIC, TEXT, public.transaction_reference_type,
    TEXT, TEXT, TEXT, TEXT)
TO service_role;

-- 5. BOOKINGS: WHAT THE APP MAY CHANGE ------------------------------------------
-- Runs as the caller, so SECURITY DEFINER functions, the hourly job and the
-- service role are not limited by it.
CREATE OR REPLACE FUNCTION public.guard_booking_payment()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'PAYMENT_PENDING' AND NOT public.has_permission('BOOKINGS', 'CREATE') THEN
      RAISE EXCEPTION 'A new booking must wait for its payment' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;

  IF public.has_permission('BOOKINGS', 'UPDATE') THEN
    RETURN NEW;
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status
     AND NOT (OLD.status = 'PENDING' AND NEW.status IN ('CONFIRMED', 'REJECTED', 'CANCELLED'))
     AND NOT (OLD.status = 'CONFIRMED' AND NEW.status = 'CANCELLED') THEN
    RAISE EXCEPTION 'You cannot change a booking from % to %', OLD.status, NEW.status
      USING ERRCODE = '42501';
  END IF;

  IF (NEW.booking_number, NEW.customer_id, NEW.bodyguard_ids, NEW.company_id,
      NEW.calculated_duration, NEW.hourly_rates, NEW.subtotal_amount, NEW.discount_amount,
      NEW.tax_percent, NEW.tax_amount, NEW.platform_commission, NEW.platform_commission_amount,
      NEW.total_amount)
    IS DISTINCT FROM
     (OLD.booking_number, OLD.customer_id, OLD.bodyguard_ids, OLD.company_id,
      OLD.calculated_duration, OLD.hourly_rates, OLD.subtotal_amount, OLD.discount_amount,
      OLD.tax_percent, OLD.tax_amount, OLD.platform_commission, OLD.platform_commission_amount,
      OLD.total_amount)
  THEN
    RAISE EXCEPTION 'The price and parties of a booking cannot be changed'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_guard_payment ON public.bookings;
CREATE TRIGGER trg_bookings_guard_payment
BEFORE INSERT OR UPDATE ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.guard_booking_payment();

-- Times cannot be added to a booking that is already paid.
DROP POLICY IF EXISTS "Customers and admins can insert booking slots" ON public.booking_slots;
CREATE POLICY "Customers and admins can insert booking slots" ON public.booking_slots
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.bookings bk
    WHERE bk.id = booking_slots.booking_id
      AND (
        (bk.customer_id = (SELECT auth.uid()) AND bk.status = 'PAYMENT_PENDING')
        OR (SELECT public.has_permission('BOOKINGS', 'CREATE'))
      )
  )
);

-- 6. ADS: A COMPANY INSERTS ONE ONLY WHILE ADS ARE FREE --------------------------
CREATE OR REPLACE FUNCTION public.set_promotion_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_today DATE := public.company_today(NEW.company_id);
  v_fee NUMERIC(10, 2);
  v_days INTEGER;
  -- True for the service role too: complete_promotion_payment() passes its terms.
  v_is_admin BOOLEAN := COALESCE(public.has_permission('PROMOTIONS', 'CREATE'), false);
BEGIN
  SELECT s.ad_fee, s.ad_duration_days
    INTO STRICT v_fee, v_days
    FROM public.admin_settings s;

  NEW.start_date := COALESCE(NEW.start_date, v_today);

  IF NOT v_is_admin THEN
    IF v_fee > 0 THEN
      RAISE EXCEPTION 'An advertisement is published once it is paid'
        USING ERRCODE = '42501';
    END IF;
    IF NEW.start_date < v_today THEN
      RAISE EXCEPTION 'Advertisement start date cannot be in the past';
    END IF;
    -- Older app versions send no end date.
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
    IF NEW.end_date < NEW.start_date THEN
      RAISE EXCEPTION 'Advertisement end date cannot be before the start date';
    END IF;
    IF NEW.end_date - NEW.start_date + 1 > 90 THEN
      RAISE EXCEPTION 'An advertisement can run for at most 90 days';
    END IF;
    NEW.amount := 0;
    NEW.status := 'ACTIVE';
  ELSE
    NEW.amount := COALESCE(NEW.amount, v_fee);
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
  END IF;

  RETURN NEW;
END;
$$;

-- 7. SMALL CHANGES TO LONG FUNCTIONS --------------------------------------------
-- Rewrites the live definition instead of repeating it, and fails loudly if the
-- expected text is not there (same approach as 20261219000002).
CREATE FUNCTION pg_temp.replace_in_function(p_name TEXT, p_old TEXT, p_new TEXT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
  v_def TEXT := pg_get_functiondef(('public.' || p_name)::regproc);
BEGIN
  IF position(p_old IN v_def) = 0 THEN
    RAISE EXCEPTION 'Expected text not found in %: %', p_name, p_old;
  END IF;
  EXECUTE replace(v_def, p_old, p_new);
END;
$$;

-- The fee is confirmed by complete_registration_payment() or, when it is 0, by
-- submit_free_registration(). A rejected account can still resubmit itself.
SELECT pg_temp.replace_in_function(
  'guard_user_status_and_role',
  'OLD.status IN (''INCOMPLETE'', ''REJECTED'') AND NEW.status = ''PENDING_APPROVAL''',
  'OLD.status = ''REJECTED'' AND NEW.status = ''PENDING_APPROVAL'''
);

-- "GuardUp admin created the advertisement for you": not for a paid one, which
-- the service role inserts. Its order still exists at that moment.
SELECT pg_temp.replace_in_function(
  'handle_admin_promotion_created',
  'IF NOT COALESCE(public.has_permission(''PROMOTIONS'', ''CREATE''), false) THEN',
  'IF NOT COALESCE(public.has_permission(''PROMOTIONS'', ''CREATE''), false)
     OR EXISTS (SELECT 1 FROM public.promotion_orders o WHERE o.id = NEW.id) THEN'
);

-- An ad payment now refers to the ad; older ones to the paying user.
SELECT pg_temp.replace_in_function(
  'notify_transaction',
  'WHERE u.id = NEW.reference_id;
    END IF;',
  'WHERE u.id = NEW.reference_id
         OR c.id = (SELECT p.company_id FROM public.promotions p WHERE p.id = NEW.reference_id);
    END IF;'
);

-- The booking of a refunded payment may be gone; its number is in the title.
SELECT pg_temp.replace_in_function(
  'notify_transaction',
  'v_booking_no := COALESCE(v_booking_no, '''');',
  'v_booking_no := COALESCE(v_booking_no, substring(NEW.title FROM ''BK-\w+''), '''');'
);

DROP FUNCTION pg_temp.replace_in_function(TEXT, TEXT, TEXT);

-- 8. REGISTRATION WITHOUT A FEE --------------------------------------------------
CREATE OR REPLACE FUNCTION public.submit_free_registration()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user public.users%ROWTYPE;
  v_fee NUMERIC;
BEGIN
  SELECT * INTO v_user FROM public.users WHERE id = auth.uid() FOR UPDATE;

  IF v_user.id IS NULL OR v_user.role NOT IN ('GUARD', 'COMPANY') THEN
    RAISE EXCEPTION 'Only guards and companies register for review' USING ERRCODE = '42501';
  END IF;

  -- Already submitted.
  IF v_user.status <> 'INCOMPLETE' THEN
    RETURN;
  END IF;

  SELECT CASE v_user.role WHEN 'COMPANY' THEN s.company_fee ELSE s.bodyguard_fee END
  INTO STRICT v_fee
  FROM public.admin_settings s;

  IF v_fee > 0 THEN
    RAISE EXCEPTION 'The registration fee has to be paid first' USING ERRCODE = '42501';
  END IF;

  UPDATE public.users
  SET status = 'PENDING_APPROVAL', updated_at = NOW()
  WHERE id = v_user.id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.submit_free_registration() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_free_registration() TO authenticated;

-- 9. UNFINISHED CHECKOUTS --------------------------------------------------------
-- A declined card no longer deletes the booking (the customer can try another
-- card), so what was never paid is removed after a day.
CREATE OR REPLACE FUNCTION public.delete_unpaid_checkouts()
RETURNS VOID
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  DELETE FROM public.bookings
  WHERE status = 'PAYMENT_PENDING' AND created_at < NOW() - INTERVAL '24 hours';

  DELETE FROM public.promotion_orders
  WHERE created_at < NOW() - INTERVAL '24 hours';
$$;

REVOKE EXECUTE ON FUNCTION public.delete_unpaid_checkouts() FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'delete_unpaid_checkouts_hourly') THEN
    PERFORM cron.unschedule('delete_unpaid_checkouts_hourly');
  END IF;
  PERFORM cron.schedule(
    'delete_unpaid_checkouts_hourly',
    '30 * * * *',
    'SELECT public.delete_unpaid_checkouts();'
  );
END $$;

NOTIFY pgrst, 'reload schema';
