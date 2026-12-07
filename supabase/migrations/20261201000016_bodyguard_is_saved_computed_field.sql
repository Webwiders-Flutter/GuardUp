-- ==============================================================================
-- MIGRATION: `is_saved` computed field on public.bodyguards
--
-- `public.saved.reference_id` has no foreign key (it points at either a
-- bodyguard or a company), so PostgREST cannot embed it. This computed field
-- tells the signed-in customer whether they saved a bodyguard ("My Guards"):
--
--   select=*,is_saved            -> heart state on cards and details
--   ...&is_saved=eq.true         -> the customer's saved guards only
--
-- SECURITY INVOKER: `public.saved` RLS already limits rows to
-- `customer_id = auth.uid()`; the explicit check keeps admins (who can read
-- every row) from seeing other customers' saves as their own.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.is_saved(public.bodyguards)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.saved s
    WHERE s.customer_id = auth.uid()
      AND s.reference_id = $1.id
      AND s.reference_type = 'GUARD'
  );
$$;

COMMENT ON FUNCTION public.is_saved(public.bodyguards) IS
  'Computed field: true when the signed-in customer saved this bodyguard (public.saved, GUARD).';

REVOKE ALL ON FUNCTION public.is_saved(public.bodyguards) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_saved(public.bodyguards) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
