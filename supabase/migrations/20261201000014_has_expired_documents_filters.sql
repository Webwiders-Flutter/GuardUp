-- ==============================================================================
-- MIGRATION: Computed-column filters for expired documents on customer listings
--
-- Lets PostgREST filter out bodyguards (solo or company-managed) and companies
-- that have at least one already-expired document (`is_lifetime = false` AND
-- `valid_till < CURRENT_DATE`), while still showing those whose documents are
-- only "about to expire" (`valid_till >= CURRENT_DATE`).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.has_expired_documents(public.bodyguards)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_documents d
    WHERE (
      d.bodyguard_id = $1.id
      OR ($1.user_id IS NOT NULL AND d.user_id = $1.user_id)
    )
      AND d.is_lifetime = false
      AND d.valid_till IS NOT NULL
      AND d.valid_till < CURRENT_DATE
  );
$$;

CREATE OR REPLACE FUNCTION public.has_expired_documents(public.companies)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_documents d
    WHERE d.user_id = $1.user_id
      AND d.is_lifetime = false
      AND d.valid_till IS NOT NULL
      AND d.valid_till < CURRENT_DATE
  );
$$;

REVOKE ALL ON FUNCTION public.has_expired_documents(public.bodyguards) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.has_expired_documents(public.bodyguards) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.has_expired_documents(public.companies) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.has_expired_documents(public.companies) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
