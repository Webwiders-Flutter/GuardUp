-- ==============================================================================
-- MIGRATION: Allow admins to read all rows in public.transactions.
-- ==============================================================================

DROP POLICY IF EXISTS "Admins can view all transactions" ON public.transactions;
CREATE POLICY "Admins can view all transactions"
  ON public.transactions
  FOR SELECT
  TO authenticated
  USING (public.is_admin());
