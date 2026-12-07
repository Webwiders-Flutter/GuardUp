-- ==============================================================================
-- MIGRATION: bodyguards_available_for_slots RPC + booking confirmation conflict
--            check and auto-rejection of overlapping pending bookings (D1, D2)
--
-- Full write-up:
--   - documentation/user_profiles.md ("Listings and filters")
--   - documentation/bookings.md
-- ==============================================================================

-- 1. Helper: check whether a weekly schedule row covers a [start_time, end_time]
CREATE OR REPLACE FUNCTION public.slot_covers_range(
  p_is_available BOOLEAN,
  p_from_time TEXT,
  p_to_time TEXT,
  p_start_time TIME,
  p_end_time TIME
)
RETURNS BOOLEAN
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_from TIME;
  v_to TIME;
BEGIN
  IF NOT COALESCE(p_is_available, false) THEN
    RETURN false;
  END IF;

  BEGIN
    v_from := to_timestamp(trim(p_from_time), 'HH12:MI AM')::time;
    v_to := to_timestamp(trim(p_to_time), 'HH12:MI AM')::time;
  EXCEPTION WHEN OTHERS THEN
    RETURN false;
  END;

  IF v_from <= v_to THEN
    RETURN p_start_time >= v_from AND p_end_time <= v_to;
  ELSIF v_to = '00:00:00'::time THEN
    -- '12:00 AM' as end-of-day means midnight (24:00:00).
    RETURN p_start_time >= v_from AND p_end_time <= '24:00:00'::time;
  ELSE
    -- Overnight shift spanning midnight: a same-day slot fits in either tail.
    RETURN p_start_time >= v_from OR p_end_time <= v_to;
  END IF;
END;
$$;

COMMENT ON FUNCTION public.slot_covers_range(BOOLEAN, TEXT, TEXT, TIME, TIME) IS
  'Returns true when an enabled user_availabilities row covers the entire [p_start_time, p_end_time] window.';

REVOKE ALL ON FUNCTION public.slot_covers_range(BOOLEAN, TEXT, TEXT, TIME, TIME) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.slot_covers_range(BOOLEAN, TEXT, TEXT, TIME, TIME) TO authenticated, service_role;

-- 2. RPC: bodyguards available for every slot in p_slots
-- p_slots: [{"date":"2026-12-05","start_time":"10:00:00","end_time":"14:00:00"}, ...]
CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(p_slots JSONB)
RETURNS SETOF public.bodyguards
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE NOT EXISTS (
    SELECT 1
    FROM jsonb_to_recordset(COALESCE(p_slots, '[]'::jsonb))
      AS s(date DATE, start_time TIME, end_time TIME)
    WHERE
      -- (D2) Weekly schedule must cover the entire slot.
      NOT EXISTS (
        SELECT 1
        FROM public.listing_availabilities(g) a
        WHERE lower(trim(a.day_of_week)) = lower(trim(to_char(s.date, 'Day')))
          AND public.slot_covers_range(
            a.is_available,
            a.from_time,
            a.to_time,
            s.start_time,
            s.end_time
          )
      )
      -- Must have no CONFIRMED booking overlapping the slot.
      OR EXISTS (
        SELECT 1
        FROM public.booking_slots bs
        JOIN public.bookings b ON b.id = bs.booking_id
        WHERE b.status = 'CONFIRMED'::public.booking_status
          AND bs.bodyguard_id = g.id
          AND bs.start_date <= s.date
          AND bs.end_date >= s.date
          AND bs.start_time < s.end_time
          AND bs.end_time > s.start_time
      )
  );
$$;

COMMENT ON FUNCTION public.bodyguards_available_for_slots(JSONB) IS
  'Returns bodyguards whose weekly schedule covers every slot in p_slots and who have no overlapping CONFIRMED booking.';

REVOKE ALL ON FUNCTION public.bodyguards_available_for_slots(JSONB) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.bodyguards_available_for_slots(JSONB) TO authenticated, service_role;

-- 3. Trigger (D1): prevent overlapping CONFIRMED bookings & auto-reject
--    overlapping PENDING bookings when a booking is confirmed.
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
      AND es.start_date <= ns.end_date
      AND es.end_date >= ns.start_date
      AND es.start_time < ns.end_time
      AND es.end_time > ns.start_time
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
        AND os.start_date <= ns.end_date
        AND os.end_date >= ns.start_date
        AND os.start_time < ns.end_time
        AND os.end_time > ns.start_time
    );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_confirmed_conflicts ON public.bookings;
CREATE TRIGGER trg_bookings_confirmed_conflicts
  AFTER UPDATE OF status ON public.bookings
  FOR EACH ROW
  WHEN (OLD.status IS DISTINCT FROM 'CONFIRMED'::public.booking_status
    AND NEW.status = 'CONFIRMED'::public.booking_status)
  EXECUTE FUNCTION public.handle_booking_confirmed_conflicts();

NOTIFY pgrst, 'reload schema';
