-- ==============================================================================
-- MIGRATION: Add confirmed_bookings computed field on public.companies
--
-- Why:
--   Company cards show how many CONFIRMED bookings the company has. Customers
--   cannot read public.bookings (RLS), so a SECURITY DEFINER computed field
--   returns just the count through the existing listing / detail selects.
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
    AND b.status = 'CONFIRMED'::public.booking_status;
$$;

COMMENT ON FUNCTION public.confirmed_bookings(public.companies) IS
  'Computed field: count of CONFIRMED bookings belonging to this company.';

REVOKE ALL ON FUNCTION public.confirmed_bookings(public.companies) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.confirmed_bookings(public.companies) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
