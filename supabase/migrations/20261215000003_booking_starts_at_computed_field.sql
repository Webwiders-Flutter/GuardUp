-- ==============================================================================
-- MIGRATION: starts_at(public.bookings) computed field
--
-- When a booking begins: the earliest start of its slots. Booking lists are
-- ordered by it, newest first (`order=starts_at.desc`).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.starts_at(public.bookings)
RETURNS timestamp
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT MIN(s.start_date + s.start_time)
  FROM public.booking_slots s
  WHERE s.booking_id = $1.id;
$$;

COMMENT ON FUNCTION public.starts_at(public.bookings) IS
  'Computed field: the earliest slot start (booking wall clock time) of a booking, NULL when it has no slots.';

REVOKE ALL ON FUNCTION public.starts_at(public.bookings) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.starts_at(public.bookings) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
