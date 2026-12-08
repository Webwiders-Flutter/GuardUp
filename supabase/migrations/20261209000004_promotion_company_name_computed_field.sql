-- `company_name(promotions)` computed field, so the admin ad search can match
-- the company name beside the title and description in one filter.
-- SECURITY INVOKER: row level security on companies still applies.

CREATE OR REPLACE FUNCTION public.company_name(public.promotions)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT c.company_name FROM public.companies c WHERE c.id = $1.company_id;
$$;

REVOKE EXECUTE ON FUNCTION public.company_name(public.promotions) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.company_name(public.promotions) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
