-- ==============================================================================
-- MIGRATION: The server checks the price of a booking
--
-- Full write-up: documentation/payments.md and documentation/bookings.md
--
-- The app calculates the price of a booking and stores it with the booking.
-- Nothing checked it, so a modified app could pay less, or raise the subtotal
-- the guard is paid from.
--
-- Now create-payment-intent calls price_booking() before charging. It calculates
-- the price again from the database. When the total is what the customer was
-- shown, it stores its own amounts and hours; otherwise nothing is charged.
-- ==============================================================================

-- 1. WHEN THE PRICE WAS CHECKED --------------------------------------------------
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS priced_at TIMESTAMPTZ;

COMMENT ON COLUMN public.bookings.priced_at IS
  'When price_booking() checked the price. No times can be added afterwards.';

-- Runs as the caller, so price_booking() is not limited by it.
CREATE OR REPLACE FUNCTION public.protect_booking_priced_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user IN ('anon', 'authenticated')
     AND NEW.priced_at IS DISTINCT FROM
         (CASE WHEN TG_OP = 'UPDATE' THEN OLD.priced_at END) THEN
    RAISE EXCEPTION 'The price check cannot be set directly.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_protect_priced_at ON public.bookings;
CREATE TRIGGER trg_bookings_protect_priced_at
BEFORE INSERT OR UPDATE OF priced_at ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.protect_booking_priced_at();

-- The row lock makes an insert and price_booking() wait for each other, so a
-- time is either in the price or refused.
CREATE OR REPLACE FUNCTION public.guard_booking_slot_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_is_open BOOLEAN;
BEGIN
  IF current_user NOT IN ('authenticated', 'anon')
     OR public.has_permission('BOOKINGS', 'CREATE') THEN
    RETURN NEW;
  END IF;

  SELECT b.status = 'PAYMENT_PENDING' AND b.priced_at IS NULL
  INTO v_is_open
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR SHARE;

  IF NOT COALESCE(v_is_open, false) THEN
    RAISE EXCEPTION 'Times cannot be added to this booking any more'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_booking_slots_guard_insert ON public.booking_slots;
CREATE TRIGGER trg_booking_slots_guard_insert
BEFORE INSERT ON public.booking_slots
FOR EACH ROW
EXECUTE FUNCTION public.guard_booking_slot_insert();

-- 2. HOURS A GUARD IS PAID FOR ---------------------------------------------------
-- The parts of the guard's working windows inside [p_start, p_end]. A window
-- that runs past midnight belongs to the day it starts. Mirrors BookingHours.of
-- in the app (core/utils/booking_hours.dart): change both together.
CREATE OR REPLACE FUNCTION public.guard_billing_windows(
  p_guard public.bodyguards,
  p_start TIMESTAMP,
  p_end TIMESTAMP
)
RETURNS TABLE (starts_at TIMESTAMP, ends_at TIMESTAMP, minutes INTEGER)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH schedule AS (
    SELECT
      lower(trim(a.day_of_week)) AS day_name,
      public.availability_time(a.from_time) AS opens,
      public.availability_time(a.to_time) AS closes
    FROM public.effective_availability(p_guard) a
    WHERE a.is_available
  ),
  windows AS (
    SELECT
      d + s.opens AS opens_at,
      d + CASE
        -- "11:59 PM" means the end of the day.
        WHEN s.closes = interval '23:59' THEN interval '24 hours'
        WHEN s.closes < s.opens THEN s.closes + interval '24 hours'
        ELSE s.closes
      END AS closes_at
    -- From the day before: its night shift can reach into the first morning.
    FROM generate_series(
      date_trunc('day', p_start) - interval '1 day', p_end, interval '1 day'
    ) AS d
    JOIN schedule s ON s.day_name = lower(trim(to_char(d, 'Day')))
    WHERE s.opens <> s.closes
  ),
  worked AS (
    SELECT GREATEST(w.opens_at, p_start) AS starts_at, LEAST(w.closes_at, p_end) AS ends_at
    FROM windows w
  )
  SELECT
    w.starts_at,
    w.ends_at,
    (EXTRACT(EPOCH FROM w.ends_at - w.starts_at) / 60)::int
  FROM worked w
  WHERE w.ends_at > w.starts_at
  ORDER BY w.starts_at;
$$;

-- 3. DISCOUNT OF THE CUSTOMER'S MEMBERSHIP ---------------------------------------
-- The plan as it was bought: a percentage with its cap, or a flat amount.
-- Mirrors UserMembershipX.discountFor in the app: change both together.
CREATE OR REPLACE FUNCTION public.membership_discount_for(p_user_id UUID, p_subtotal NUMERIC)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH plan AS (
    SELECT
      m.start_date,
      COALESCE((m.plan_snapshot ->> 'discount')::numeric, 0) AS discount,
      m.plan_snapshot ->> 'discount_type' = 'FLAT' AS is_flat,
      NULLIF((m.plan_snapshot ->> 'discount_upto')::numeric, 0) AS upto
    FROM public.user_memberships m
    WHERE m.user_id = p_user_id
      AND m.status = 'paid'
      AND m.end_date >= (now() AT TIME ZONE 'UTC')::date
    ORDER BY m.end_date DESC
    LIMIT 1
  )
  SELECT COALESCE(
    (
      SELECT LEAST(
        CASE WHEN p.is_flat THEN p.discount ELSE LEAST(p_subtotal * p.discount / 100, p.upto) END,
        p_subtotal
      )
      FROM plan p
      WHERE p.start_date <= (now() AT TIME ZONE 'UTC')::date
    ),
    0
  );
$$;

-- 4. THE PRICE -------------------------------------------------------------------
-- The amount to charge for an unpaid booking. NULL when it is not the total the
-- customer was shown (a cent of rounding is allowed) or the booking has a guard
-- without paid hours: then nothing is stored and nothing may be charged.
CREATE OR REPLACE FUNCTION public.price_booking(p_booking_id UUID)
RETURNS NUMERIC
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_rates NUMERIC[];
  v_subtotal NUMERIC;
  v_discount NUMERIC;
  v_tax_percent NUMERIC;
  v_commission_percent NUMERIC;
  v_total NUMERIC;
  v_is_complete BOOLEAN;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id FOR UPDATE;
  IF v_booking.id IS NULL OR v_booking.status <> 'PAYMENT_PENDING' THEN
    RETURN NULL;
  END IF;

  -- In the order of bodyguard_ids, like hourly_rates.
  SELECT array_agg(COALESCE(g.hourly_rate, 0) ORDER BY i.position)
  INTO v_rates
  FROM unnest(v_booking.bodyguard_ids) WITH ORDINALITY AS i(id, position)
  LEFT JOIN public.bodyguards g ON g.id = i.id;

  -- Hours are rounded up to a whole hour per slot.
  WITH slot_hours AS (
    SELECT
      s.bodyguard_id,
      g.hourly_rate,
      (
        SELECT ceil(COALESCE(sum(w.minutes), 0) / 60.0)
        FROM public.guard_billing_windows(
          g, s.start_date + s.start_time, s.end_date + s.end_time
        ) w
      ) AS hours
    FROM public.booking_slots s
    LEFT JOIN public.bodyguards g ON g.id = s.bodyguard_id
    WHERE s.booking_id = p_booking_id
  )
  SELECT
    sum(h.hourly_rate * h.hours),
    COALESCE(bool_and(h.hours > 0 AND h.bodyguard_id = ANY (v_booking.bodyguard_ids)), false)
      AND array_agg(h.bodyguard_id) @> v_booking.bodyguard_ids
  INTO v_subtotal, v_is_complete
  FROM slot_hours h;

  IF NOT COALESCE(v_is_complete, false) OR COALESCE(v_subtotal, 0) <= 0 THEN
    RETURN NULL;
  END IF;

  SELECT s.tax_percentage, s.admin_commission_percentage
  INTO STRICT v_tax_percent, v_commission_percent
  FROM public.admin_settings s;

  v_discount := public.membership_discount_for(v_booking.customer_id, v_subtotal);
  v_total := round((v_subtotal - v_discount) * (1 + v_tax_percent / 100), 2);

  IF abs(v_total - v_booking.total_amount) > 0.01 THEN
    RETURN NULL;
  END IF;

  UPDATE public.bookings
  SET
    hourly_rates = v_rates,
    -- The hours that, at the guards' combined rate, give the subtotal.
    calculated_duration = v_subtotal / (SELECT sum(r) FROM unnest(v_rates) AS r),
    subtotal_amount = v_subtotal,
    discount_amount = v_discount,
    tax_percent = v_tax_percent,
    tax_amount = (v_subtotal - v_discount) * v_tax_percent / 100,
    platform_commission = v_commission_percent,
    platform_commission_amount = v_subtotal * v_commission_percent / 100,
    total_amount = v_total,
    priced_at = NOW()
  WHERE id = p_booking_id;

  UPDATE public.booking_slots s
  SET hours = b.hours, billing_windows = b.windows
  FROM (
    SELECT
      x.id,
      ceil(sum(w.minutes) / 60.0) AS hours,
      jsonb_agg(
        jsonb_build_object(
          'start', to_char(w.starts_at, 'YYYY-MM-DD"T"HH24:MI:SS.MS'),
          'end', to_char(w.ends_at, 'YYYY-MM-DD"T"HH24:MI:SS.MS'),
          'minutes', w.minutes
        ) ORDER BY w.starts_at
      ) AS windows
    FROM public.booking_slots x
    JOIN public.bodyguards g ON g.id = x.bodyguard_id
    CROSS JOIN LATERAL public.guard_billing_windows(
      g, x.start_date + x.start_time, x.end_date + x.end_time
    ) w
    WHERE x.booking_id = p_booking_id
    GROUP BY x.id
  ) b
  WHERE s.id = b.id;

  RETURN v_total;
END;
$$;

REVOKE EXECUTE ON FUNCTION
  public.guard_billing_windows(public.bodyguards, TIMESTAMP, TIMESTAMP),
  public.membership_discount_for(UUID, NUMERIC),
  public.price_booking(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.price_booking(UUID) TO service_role;

NOTIFY pgrst, 'reload schema';
