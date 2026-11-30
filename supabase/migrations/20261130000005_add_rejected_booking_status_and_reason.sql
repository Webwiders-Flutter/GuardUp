-- ==============================================================================
-- MIGRATION: Add REJECTED to public.booking_status, rejection_reason to
-- public.bookings, and get_confirmed_booked_slots RPC
-- ==============================================================================

-- 1. Add REJECTED enum value
ALTER TYPE public.booking_status ADD VALUE IF NOT EXISTS 'REJECTED';

-- 2. Add rejection_reason column to public.bookings
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT NULL;

COMMENT ON COLUMN public.bookings.rejection_reason IS
  'Optional reason provided when a booking is rejected by a bodyguard or company.';

-- 3. RPC: return only CONFIRMED booked slots for availability checks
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
  SELECT s.*
  FROM public.booking_slots s
  INNER JOIN public.bookings b ON b.id = s.booking_id
  WHERE b.status = 'CONFIRMED'::public.booking_status
    AND s.bodyguard_id = ANY(p_bodyguard_ids)
    AND s.start_date <= p_date
    AND s.end_date >= p_date
  ORDER BY s.start_time ASC;
$$;

COMMENT ON FUNCTION public.get_confirmed_booked_slots(UUID[], DATE) IS
  'Returns booking_slots for the given bodyguards on p_date where the parent booking is CONFIRMED.';

REVOKE ALL ON FUNCTION public.get_confirmed_booked_slots(UUID[], DATE) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_confirmed_booked_slots(UUID[], DATE) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
