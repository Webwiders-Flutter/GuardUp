-- ==============================================================================
-- MIGRATION: A transaction of 0 is skipped
--
-- transactions.amount must be above 0, so recording a 0 failed and undid what
-- it belonged to. Now the row is left out without an error and the rest goes on.
-- The amount is already rounded to cents here, so 0.004 is skipped too.
-- A negative or missing amount is still an error.
--
-- Full write-up: documentation/payments.md
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.skip_zero_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  -- NULL from a BEFORE trigger skips the row; no notification is sent for it.
  RETURN NULL;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.skip_zero_transaction() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_transactions_skip_zero ON public.transactions;
CREATE TRIGGER trg_transactions_skip_zero
BEFORE INSERT ON public.transactions
FOR EACH ROW
WHEN (NEW.amount = 0)
EXECUTE FUNCTION public.skip_zero_transaction();
