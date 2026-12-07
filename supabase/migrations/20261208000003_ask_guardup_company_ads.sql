-- Migration: lets Ask GuardUp list the ads of one company.
-- Same rules as 20261208000000_ask_guardup_read_functions.sql.

DROP FUNCTION IF EXISTS public.assistant_ads(text, integer);

-- Ads by state, newest first. p_state: ACTIVE | DEACTIVE | BLOCKED | EXPIRED,
-- with the same meaning as assistant_ad_overview(). p_company_id is the
-- company's account id.
CREATE OR REPLACE FUNCTION public.assistant_ads(
  p_state text DEFAULT NULL,
  p_limit integer DEFAULT 5,
  p_company_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH ads AS (
      SELECT p.id, p.title, p.start_date, p.end_date, p.amount, p.suspension_reason,
             p.created_at, c.company_name,
             CASE
               WHEN p.status <> 'BLOCKED' AND p.end_date < CURRENT_DATE THEN 'EXPIRED'
               ELSE p.status::text
             END AS state
      FROM public.promotions p
      LEFT JOIN public.companies c ON c.id = p.company_id
      WHERE p_company_id IS NULL OR c.user_id = p_company_id
    ),
    matches AS (SELECT * FROM ads WHERE p_state IS NULL OR state = p_state)
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC)
        FROM (
          SELECT * FROM matches
          ORDER BY created_at DESC
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.assistant_ads(text, integer, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assistant_ads(text, integer, uuid)
  TO authenticated, service_role;
