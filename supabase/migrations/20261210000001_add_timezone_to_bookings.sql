-- ==============================================================================
-- MIGRATION: bookings.timezone and time-zone aware is_completed
--
-- Slot dates and times are wall-clock values at the booking location. The time
-- zone says which wall clock, so they can be compared with NOW().
-- See documentation/bookings.md.
-- ==============================================================================

-- 1. Column --------------------------------------------------------------------
-- The default covers existing rows and app versions that do not send a zone.
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata';

COMMENT ON COLUMN public.bookings.timezone IS
  'IANA time zone of the booking location (e.g. Europe/London). booking_slots dates and times are local to it.';

-- 2. Guard ---------------------------------------------------------------------
-- An unknown name would make every query using is_completed fail, and a changed
-- one would move the completion time, so parties cannot change it afterwards.
CREATE OR REPLACE FUNCTION public.enforce_booking_timezone()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.timezone IS NOT DISTINCT FROM OLD.timezone THEN
      RETURN NEW;
    END IF;
    IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
      RAISE EXCEPTION 'The booking time zone cannot be changed' USING ERRCODE = '42501';
    END IF;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_timezone_names WHERE name = NEW.timezone) THEN
    RAISE EXCEPTION 'Unknown time zone: %', NEW.timezone USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.enforce_booking_timezone()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_bookings_timezone ON public.bookings;
CREATE TRIGGER trg_bookings_timezone
BEFORE INSERT OR UPDATE ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.enforce_booking_timezone();

-- 3. is_completed: compare each slot end in the booking's time zone ------------
CREATE OR REPLACE FUNCTION public.is_completed(public.bookings)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    $1.status = 'CONFIRMED'::public.booking_status
    AND EXISTS (
      SELECT 1 FROM public.booking_slots s WHERE s.booking_id = $1.id
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.booking_slots s
      WHERE s.booking_id = $1.id
        AND ((s.end_date + s.end_time) AT TIME ZONE $1.timezone) > NOW()
    );
$$;

NOTIFY pgrst, 'reload schema';
