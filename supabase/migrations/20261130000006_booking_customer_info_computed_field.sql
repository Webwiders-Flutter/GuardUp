-- ==============================================================================
-- MIGRATION: Add customer_info(public.bookings) computed field
--
-- Why:
--   public.users is readable only by its owner and admins, so a guard or
--   company embedding `customer:users!bookings_customer_id_fkey(...)` gets
--   `customer: null` and falls back to default placeholder details.
--   Exposing `customer_info(public.bookings)` as SECURITY DEFINER returns only
--   the customer's display id, name, and profile_image_url for bookings the
--   caller already has SELECT access to via bookings RLS.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.customer_info(public.bookings)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT jsonb_build_object(
    'id', u.id,
    'name', u.name,
    'profile_image_url', u.profile_image_url
  )
  FROM public.users u
  WHERE u.id = $1.customer_id;
$$;

COMMENT ON FUNCTION public.customer_info(public.bookings) IS
  'Computed field: basic customer display info (id, name, profile_image_url) for a booking without exposing public.users.';

REVOKE ALL ON FUNCTION public.customer_info(public.bookings) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.customer_info(public.bookings) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
