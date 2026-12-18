-- ==============================================================================
-- MIGRATION: confirmed_bookings(companies) also counts COMPLETED bookings
--
-- Why:
--   COMPLETED is its own status, so a booking left the count once it finished
--   and the company card figure fell as jobs were done. The card shows the
--   bookings a company has taken on: CONFIRMED (upcoming / running) plus
--   COMPLETED (done). The function name is kept so the app select is unchanged.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.confirmed_bookings(public.companies)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT count(*)::integer
  FROM public.bookings b
  WHERE b.company_id = $1.id
    AND b.status IN (
      'CONFIRMED'::public.booking_status,
      'COMPLETED'::public.booking_status
    );
$$;

COMMENT ON FUNCTION public.confirmed_bookings(public.companies) IS
  'Computed field: count of CONFIRMED and COMPLETED bookings belonging to this company.';

NOTIFY pgrst, 'reload schema';
