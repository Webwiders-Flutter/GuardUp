-- ==============================================================================
-- MIGRATION: Total earnings are what was credited to admin accounts
--
-- Money that only passes between customers, companies and guards is not
-- counted. Advertisement fees, previously left out, now are.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.get_admin_total_earnings()
RETURNS NUMERIC(12, 2)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(SUM(t.amount), 0.00)::numeric(12, 2)
  FROM public.transactions t
  JOIN public.users u ON u.id = t.user_id
  WHERE public.is_admin()
    AND u.role = 'ADMIN'
    AND t.type = 'credit'::public.transaction_type
    AND t.status = 'completed'::public.transaction_status;
$$;

REVOKE ALL ON FUNCTION public.get_admin_total_earnings() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_admin_total_earnings() TO authenticated;

NOTIFY pgrst, 'reload schema';
