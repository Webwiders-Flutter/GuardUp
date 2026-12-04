-- ==============================================================================
-- MIGRATION: Remove ON_GOING and COMPLETED from public.booking_status
-- and add is_completed(public.bookings) computed field
-- ==============================================================================

-- 1. Migrate any existing ON_GOING / COMPLETED rows to CONFIRMED
UPDATE public.bookings
SET status = 'CONFIRMED'::public.booking_status
WHERE status::text IN ('ON_GOING', 'COMPLETED');

-- 2. Replace enum without ON_GOING and COMPLETED
DO $$ BEGIN
  CREATE TYPE public.booking_status_new AS ENUM (
    'PENDING',
    'CONFIRMED',
    'CANCELLED'
  );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE public.bookings
  ALTER COLUMN status DROP DEFAULT;

ALTER TABLE public.bookings
  ALTER COLUMN status TYPE public.booking_status_new
  USING status::text::public.booking_status_new;

DROP TYPE IF EXISTS public.booking_status;
ALTER TYPE public.booking_status_new RENAME TO booking_status;

ALTER TABLE public.bookings
  ALTER COLUMN status SET DEFAULT 'PENDING'::public.booking_status;

-- 3. Computed field: is_completed(public.bookings) -----------------------------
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
        AND (s.end_date + s.end_time) > NOW()
    );
$$;

COMMENT ON FUNCTION public.is_completed(public.bookings) IS
  'Computed field: true when a CONFIRMED booking has at least one slot and all slots have ended.';

REVOKE ALL ON FUNCTION public.is_completed(public.bookings) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_completed(public.bookings) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
