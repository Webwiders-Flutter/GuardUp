-- =============================================================================
-- MIGRATION: Default hours for bodyguards without availability
--
-- A bodyguard with no working day set is treated as working
-- admin_settings.default_start_hour to default_end_hour on every day, both in
-- the booking search and in "available now".
--
-- Full write-up: documentation/bookings.md
-- =============================================================================

-- The set schedule, or the default hours on all seven days. Mirrors
-- UnsetAvailabilityX.withDefaultHours in the app.
CREATE OR REPLACE FUNCTION public.effective_availability(p_guard public.bodyguards)
RETURNS TABLE (day_of_week TEXT, is_available BOOLEAN, from_time TEXT, to_time TEXT)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH own AS (
    SELECT a.day_of_week::text AS day_of_week, a.is_available,
           a.from_time::text AS from_time, a.to_time::text AS to_time
    FROM public.listing_availabilities(p_guard) a
  ),
  hours AS (
    SELECT
      COALESCE(max(s.default_start_hour), 10) AS starts,
      COALESCE(max(s.default_end_hour), 19) AS ends
    FROM public.admin_settings s
  )
  SELECT o.day_of_week, o.is_available, o.from_time, o.to_time
  FROM own o
  WHERE EXISTS (SELECT 1 FROM own w WHERE w.is_available)
  UNION ALL
  SELECT
    d.name,
    true,
    to_char(make_time(h.starts, 0, 0), 'HH12:MI AM'),
    CASE WHEN h.ends = 24 THEN '11:59 PM' ELSE to_char(make_time(h.ends, 0, 0), 'HH12:MI AM') END
  FROM hours h
  CROSS JOIN unnest(ARRAY[
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'
  ]) AS d(name)
  WHERE NOT EXISTS (SELECT 1 FROM own w WHERE w.is_available);
$$;

REVOKE ALL ON FUNCTION public.effective_availability(public.bodyguards) FROM PUBLIC, anon, authenticated;

-- Booking search and confirmation.
CREATE OR REPLACE FUNCTION public.bodyguard_covers(
  p_guard public.bodyguards,
  p_start TIMESTAMP,
  p_end TIMESTAMP
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH shifts AS (
    SELECT
      d::date AS day,
      public.availability_time(a.from_time) AS starts,
      -- "11:59 PM" means the end of the day.
      CASE
        WHEN public.availability_time(a.to_time) = interval '23:59'
          THEN interval '24 hours'
        ELSE public.availability_time(a.to_time)
      END AS ends
    -- From the day before: its night shift can cover the first morning.
    FROM generate_series(
      date_trunc('day', p_start) - interval '1 day', p_end, interval '1 day'
    ) AS d
    JOIN public.effective_availability(p_guard) a
      ON a.is_available
     AND lower(trim(a.day_of_week)) = lower(trim(to_char(d, 'Day')))
  )
  SELECT COALESCE(
    range_agg(
      tsrange(
        day + starts,
        day + ends + CASE WHEN ends < starts THEN interval '1 day' ELSE interval '0' END
      )
    ) @> tsrange(p_start, p_end),
    false
  )
  FROM shifts
  WHERE starts <> ends;
$$;

-- The "available now" badge and filter.
CREATE OR REPLACE FUNCTION public.is_available_now(public.bodyguards)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_day text;
  v_now_time time;
  v_is_open boolean;
BEGIN
  -- Default to Asia/Kolkata (IST) since GuardUp operatives are configured in IST.
  v_day := lower(trim(to_char(CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata', 'Day')));
  v_now_time := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::time;

  SELECT public.slot_covers_time(ua.is_available, ua.from_time, ua.to_time, v_now_time)
  INTO v_is_open
  FROM public.effective_availability($1) ua
  WHERE lower(trim(ua.day_of_week)) = v_day
  LIMIT 1;

  RETURN COALESCE(v_is_open, false);
END;
$$;

NOTIFY pgrst, 'reload schema';
