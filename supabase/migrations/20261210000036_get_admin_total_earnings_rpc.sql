-- ==============================================================================
-- MIGRATION: RPC to compute total admin earnings in SQL instead of fetching all
--            transaction rows to the client.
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
  WHERE public.is_admin()
    AND t.type = 'credit'::public.transaction_type
    AND t.status = 'completed'::public.transaction_status
    AND t.reason IN (
      'booking_commission'::public.transaction_reason,
      'registration_payment'::public.transaction_reason
    );
$$;

REVOKE ALL ON FUNCTION public.get_admin_total_earnings() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_admin_total_earnings() TO authenticated;
