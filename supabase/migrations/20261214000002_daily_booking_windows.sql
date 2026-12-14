-- =============================================================================
-- MIGRATION: Daily booking windows
--
-- A customer picks a start date, an end date and the hours worked every day.
-- Each day is one booking_slots row per guard; a night shift ends on the next
-- day (end_date = start_date + 1). A guard can be booked only when every day is
-- inside their weekly availability and free of CONFIRMED bookings.
--
-- 1. New: bodyguard_covers, get_busy_periods
-- 2. Slot search and clash checks handle windows that end on the next day
--
-- Full write-up: documentation/bookings.md
-- =============================================================================

-- 1. Functions -----------------------------------------------------------------

-- "09:00 AM" as time since midnight; NULL when it cannot be read.
CREATE OR REPLACE FUNCTION public.availability_time(p_text TEXT)
RETURNS INTERVAL
LANGUAGE plpgsql
IMMUTABLE
SET search_path = public
AS $$
BEGIN
  RETURN to_timestamp(trim(p_text), 'HH12:MI AM')::time::interval;
EXCEPTION WHEN OTHERS THEN
  RETURN NULL;
END;
$$;

-- Whether the guard's weekly availability covers all of [p_start, p_end]. An
-- overnight shift runs into the next day, and shifts that touch are joined.
-- Mirrors BookingCoverage in the app.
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
    JOIN public.listing_availabilities(p_guard) a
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

-- CONFIRMED periods of the guards that overlap [p_start, p_end].
CREATE OR REPLACE FUNCTION public.get_busy_periods(
  p_bodyguard_ids UUID[],
  p_start TIMESTAMP,
  p_end TIMESTAMP
)
RETURNS SETOF public.booking_slots
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT s.*
  FROM public.booking_slots s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE b.status = 'CONFIRMED'::public.booking_status
    AND s.bodyguard_id = ANY(p_bodyguard_ids)
    AND (s.start_date + s.start_time) < p_end
    AND (s.end_date + s.end_time) > p_start
  ORDER BY s.start_date, s.start_time;
$$;

REVOKE ALL ON FUNCTION public.availability_time(TEXT) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.bodyguard_covers(public.bodyguards, TIMESTAMP, TIMESTAMP) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_busy_periods(UUID[], TIMESTAMP, TIMESTAMP) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.availability_time(TEXT) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_busy_periods(UUID[], TIMESTAMP, TIMESTAMP) TO authenticated, service_role;

-- 2. Slot search and clash checks ----------------------------------------------

CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(
  p_slots jsonb,
  p_exclude_expired_documents boolean DEFAULT false
)
RETURNS SETOF public.bodyguards
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE
    (
      g.user_id = auth.uid()
      OR (g.company_id IS NOT NULL AND g.company_id = public.my_company_id())
      OR public.is_admin()
      OR public.is_bodyguard_listed(g.id)
    )
    AND NOT public.is_blocked_for_me(g)
    AND (
      NOT COALESCE(p_exclude_expired_documents, false)
      OR NOT EXISTS (
        SELECT 1
        FROM public.user_documents d
        WHERE (
            d.bodyguard_id = g.id
            OR (g.user_id IS NOT NULL AND d.user_id = g.user_id)
          )
          AND d.is_lifetime = false
          AND d.valid_till IS NOT NULL
          AND d.valid_till < CURRENT_DATE
      )
    )
    AND NOT EXISTS (
      SELECT 1
      FROM jsonb_to_recordset(COALESCE(p_slots, '[]'::jsonb))
        AS s(date date, start_time time, end_time time)
      -- A night shift ("22:00" to "06:00") ends on the next day.
      CROSS JOIN LATERAL (
        SELECT
          s.date + s.start_time AS starts,
          s.date + s.end_time
            + CASE WHEN s.end_time <= s.start_time THEN interval '1 day' ELSE interval '0' END AS ends
      ) w
      WHERE NOT public.bodyguard_covers(g, w.starts, w.ends)
        OR EXISTS (
          SELECT 1
          FROM public.booking_slots bs
          JOIN public.bookings b ON b.id = bs.booking_id
          WHERE b.status = 'CONFIRMED'::public.booking_status
            AND bs.bodyguard_id = g.id
            AND (bs.start_date + bs.start_time) < w.ends
            AND (bs.end_date + bs.end_time) > w.starts
        )
    );
$$;

CREATE OR REPLACE FUNCTION public.handle_booking_confirmed_conflicts()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Fail if any slot of this booking overlaps an already-CONFIRMED booking
  -- for the same bodyguard.
  IF EXISTS (
    SELECT 1
    FROM public.booking_slots ns
    JOIN public.booking_slots es ON es.bodyguard_id = ns.bodyguard_id
    JOIN public.bookings eb ON eb.id = es.booking_id
    WHERE ns.booking_id = NEW.id
      AND ns.bodyguard_id IS NOT NULL
      AND eb.id <> NEW.id
      AND eb.status = 'CONFIRMED'::public.booking_status
      AND (es.start_date + es.start_time) < (ns.end_date + ns.end_time)
      AND (es.end_date + es.end_time) > (ns.start_date + ns.start_time)
  ) THEN
    RAISE EXCEPTION 'One or more bodyguards already have a confirmed booking overlapping these slots.'
      USING ERRCODE = '23P01';
  END IF;

  -- Reject other PENDING bookings that overlap any of this booking's slots
  -- for the same bodyguard(s).
  UPDATE public.bookings ob
  SET
    status = 'REJECTED'::public.booking_status,
    rejection_reason = COALESCE(
      NULLIF(btrim(ob.rejection_reason), ''),
      'Selected guard is no longer available for this time slot.'
    ),
    updated_at = NOW()
  WHERE ob.id <> NEW.id
    AND ob.status = 'PENDING'::public.booking_status
    AND EXISTS (
      SELECT 1
      FROM public.booking_slots ns
      JOIN public.booking_slots os ON os.bodyguard_id = ns.bodyguard_id
      WHERE ns.booking_id = NEW.id
        AND os.booking_id = ob.id
        AND ns.bodyguard_id IS NOT NULL
        AND (os.start_date + os.start_time) < (ns.end_date + ns.end_time)
        AND (os.end_date + os.end_time) > (ns.start_date + ns.start_time)
    );

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_conflicting_pending_bookings(
  p_booking_id uuid
)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT DISTINCT ob.*
  FROM public.bookings ob
  WHERE ob.id <> p_booking_id
    AND ob.status = 'PENDING'::public.booking_status
    AND EXISTS (
      SELECT 1
      FROM public.bookings src
      WHERE src.id = p_booking_id
        AND (
          public.is_admin()
          OR EXISTS (
            SELECT 1 FROM public.bodyguards b
            WHERE b.user_id = auth.uid() AND b.id = ANY (src.bodyguard_ids)
          )
          OR EXISTS (
            SELECT 1 FROM public.companies c
            WHERE c.user_id = auth.uid()
              AND (
                c.id = src.company_id
                OR EXISTS (
                  SELECT 1 FROM public.bodyguards b
                  WHERE b.company_id = c.id AND b.id = ANY (src.bodyguard_ids)
                )
              )
          )
        )
    )
    AND EXISTS (
      SELECT 1
      FROM public.booking_slots ns
      JOIN public.booking_slots os ON os.bodyguard_id = ns.bodyguard_id
      WHERE ns.booking_id = p_booking_id
        AND os.booking_id = ob.id
        AND ns.bodyguard_id IS NOT NULL
        AND (os.start_date + os.start_time) < (ns.end_date + ns.end_time)
        AND (os.end_date + os.end_time) > (ns.start_date + ns.start_time)
    )
  ORDER BY ob.created_at DESC;
$$;

-- A period is cut to the part that falls on p_date.
CREATE OR REPLACE FUNCTION public.get_confirmed_booked_slots(
  p_bodyguard_ids UUID[],
  p_date DATE
)
RETURNS SETOF public.booking_slots
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (jsonb_populate_record(
    s,
    jsonb_build_object(
      'start_date', p_date,
      'end_date', p_date,
      'start_time', CASE WHEN s.start_date < p_date THEN '00:00:00'::time ELSE s.start_time END,
      'end_time', CASE WHEN s.end_date > p_date THEN '23:59:59'::time ELSE s.end_time END
    )
  )).*
  FROM public.booking_slots s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE b.status = 'CONFIRMED'::public.booking_status
    AND s.bodyguard_id = ANY(p_bodyguard_ids)
    AND (s.start_date + s.start_time) < (p_date + 1)::timestamp
    AND (s.end_date + s.end_time) > p_date::timestamp
  ORDER BY s.start_time;
$$;

NOTIFY pgrst, 'reload schema';
