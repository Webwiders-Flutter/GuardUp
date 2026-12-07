-- =============================================================================
-- MIGRATION: Random live promotions for the customer home slider
--
-- PostgREST cannot order randomly, so the pick happens here. Applies the same
-- company rules as the customer company list (active account, no expired
-- documents), so "Book Now" never opens a hidden company.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

CREATE OR REPLACE FUNCTION public.get_random_live_promotions(
  p_limit INTEGER DEFAULT 5
)
RETURNS SETOF public.promotions
LANGUAGE sql
VOLATILE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT p.*
  FROM public.promotions p
  JOIN public.companies c ON c.id = p.company_id
  WHERE p.status = 'ACTIVE'
    AND (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
      BETWEEN p.start_date AND p.end_date
    AND public.account_status(c) = 'ACTIVE'
    AND NOT public.has_expired_documents(c)
  ORDER BY random()
  LIMIT LEAST(GREATEST(p_limit, 0), 20);
$$;

REVOKE ALL ON FUNCTION public.get_random_live_promotions(INTEGER) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_random_live_promotions(INTEGER)
  TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
