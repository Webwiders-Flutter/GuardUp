-- ==============================================================================
-- MIGRATION: A withdrawal is deducted when it is accepted, not when requested
--
-- Before: a pending request already reduced the wallet balance (reserved), and
-- a rejection gave it back.
-- Now:    the balance does not change while a request is pending. Accepting it
--         (status completed) deducts the amount; rejecting it changes nothing.
--         The user still cannot send a second request while one is pending
--         (request_withdrawal checks that first).
--
-- Full write-up: documentation/withdrawals.md
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.wallet_balance_for(p_user_id UUID)
RETURNS NUMERIC
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT COALESCE(SUM(
    CASE
      WHEN t.reference_type = 'booking'
           AND t.status = 'completed'
        THEN CASE WHEN t.type = 'credit' THEN t.amount ELSE -t.amount END
      WHEN t.reference_type = 'withdrawal'
           AND t.status = 'completed'
        THEN -t.amount
      ELSE 0
    END
  ), 0)::numeric(12, 2)
  FROM public.transactions t
  WHERE t.user_id = p_user_id;
$$;

-- The rejection notification no longer says the amount was credited back: it
-- was never deducted. Patched in place from the live definition.
DO $$
DECLARE
  v_def text;
  v_patched text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
  FROM pg_proc p
  WHERE p.proname = 'notify_transaction'
    AND p.pronamespace = 'public'::regnamespace;

  IF v_def IS NULL THEN
    RAISE EXCEPTION 'notify_transaction() not found';
  END IF;

  v_patched := replace(
    v_def,
    E'\n        || ''. The amount was credited back to your wallet.'';',
    E'\n        || ''.'';'
  );
  IF v_patched = v_def THEN
    RAISE EXCEPTION 'notify_transaction(): rejection wording not found';
  END IF;

  EXECUTE v_patched;
END;
$$;
