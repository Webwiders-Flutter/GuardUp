-- ==============================================================================
-- MIGRATION: Company time zone for advertisements + starts_at as a real instant
--
-- 1. companies.timezone: IANA zone of the company's location, written by the app
--    from the company's coordinates (like bookings.timezone). An advertisement's
--    run dates are days on that company's clock, so an ad starts and ends at the
--    company's midnight, not India's. Replaces the fixed 'Asia/Kolkata' in the
--    advertisement rules (the default keeps existing companies exactly as they
--    were).
-- 2. starts_at(bookings) returns timestamptz: the earliest slot start as a real
--    instant (slot wall clock read in the booking's timezone), so lists sort by
--    true start across time zones.
--
-- Full write-up: documentation/promotions.md, documentation/bookings.md
-- ==============================================================================

-- 1. companies.timezone --------------------------------------------------------
ALTER TABLE public.companies
  ADD COLUMN IF NOT EXISTS timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata';

COMMENT ON COLUMN public.companies.timezone IS
  'IANA time zone of the company location (e.g. Europe/London). Advertisement run dates are days on this clock.';

CREATE OR REPLACE FUNCTION public.enforce_company_timezone()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_timezone_names WHERE name = NEW.timezone) THEN
    RAISE EXCEPTION 'Unknown time zone: %', NEW.timezone USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.enforce_company_timezone()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS enforce_company_timezone ON public.companies;
CREATE TRIGGER enforce_company_timezone
BEFORE INSERT OR UPDATE OF timezone ON public.companies
FOR EACH ROW
EXECUTE FUNCTION public.enforce_company_timezone();

-- Today's date on a company's clock ('Asia/Kolkata' for an unknown company).
CREATE OR REPLACE FUNCTION public.company_today(p_company_id UUID)
RETURNS DATE
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (CURRENT_TIMESTAMP AT TIME ZONE COALESCE(
    (SELECT c.timezone FROM public.companies c WHERE c.id = p_company_id),
    'Asia/Kolkata'
  ))::date;
$$;

REVOKE ALL ON FUNCTION public.company_today(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.company_today(UUID) TO authenticated, service_role;

-- 2. Advertisement rules on the company clock ----------------------------------
-- Terms of a new advertisement: "today" is the company's today.
CREATE OR REPLACE FUNCTION public.set_promotion_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_today DATE := public.company_today(NEW.company_id);
  v_fee NUMERIC(10, 2);
  v_days INTEGER;
  v_is_admin BOOLEAN := COALESCE(public.is_admin(), false);
BEGIN
  SELECT s.ad_fee, s.ad_duration_days
    INTO STRICT v_fee, v_days
    FROM public.admin_settings s;

  NEW.start_date := COALESCE(NEW.start_date, v_today);

  IF NOT v_is_admin THEN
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
    -- ad_fee is the price of one day.
    NEW.amount := v_fee * (NEW.end_date - NEW.start_date + 1);
    NEW.status := 'ACTIVE';
  ELSE
    NEW.amount := COALESCE(NEW.amount, v_fee);
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
  END IF;

  RETURN NEW;
END;
$$;

-- Home ad slider: an ad is live on its company's clock.
CREATE OR REPLACE FUNCTION public.get_random_live_promotions(
  p_limit INTEGER DEFAULT 5
)
RETURNS SETOF public.promotions
LANGUAGE sql
VOLATILE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT p.*
  FROM public.promotions p
  JOIN public.companies c ON c.id = p.company_id
  WHERE p.status = 'ACTIVE'
    AND (CURRENT_TIMESTAMP AT TIME ZONE c.timezone)::date
      BETWEEN p.start_date AND p.end_date
    AND public.account_status(c) = 'ACTIVE'
    AND NOT public.has_expired_documents(c)
    AND NOT public.is_blocked_for_me(c)
  ORDER BY random()
  LIMIT LEAST(GREATEST(p_limit, 0), 20);
$$;

-- Who can see an advertisement: live ones are judged on the company clock.
DROP POLICY IF EXISTS "Users can view live or own promotions, admin all" ON public.promotions;
CREATE POLICY "Users can view live or own promotions, admin all"
  ON public.promotions FOR SELECT TO authenticated
  USING (
    (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id AND c.user_id = (select auth.uid())
    )
    OR (
      status = 'ACTIVE'
      AND EXISTS (
        SELECT 1 FROM public.companies c
        WHERE c.id = promotions.company_id
          AND (CURRENT_TIMESTAMP AT TIME ZONE c.timezone)::date
            BETWEEN promotions.start_date AND promotions.end_date
          AND public.account_status(c) = 'ACTIVE'
      )
    )
  );

-- 3. starts_at as a real instant -----------------------------------------------
DROP FUNCTION IF EXISTS public.starts_at(public.bookings);

CREATE FUNCTION public.starts_at(public.bookings)
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT MIN((s.start_date + s.start_time) AT TIME ZONE $1.timezone)
  FROM public.booking_slots s
  WHERE s.booking_id = $1.id;
$$;

COMMENT ON FUNCTION public.starts_at(public.bookings) IS
  'Computed field: the earliest slot start of a booking as a real instant (slot wall clock read in bookings.timezone), NULL when it has no slots.';

REVOKE ALL ON FUNCTION public.starts_at(public.bookings) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.starts_at(public.bookings) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
