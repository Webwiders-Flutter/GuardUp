-- ==============================================================================
-- MIGRATION: Withdrawal requests
--
-- Full write-up: documentation/withdrawals.md
--
-- A guard or company asks to withdraw its whole wallet balance to one of its
-- bank accounts. The admin accepts or rejects the request.
--
--   1. transactions.rejection_reason
--   2. withdrawal_status, withdrawal_requests (+ one pending request per user)
--   3. wallet_balance_for(), get_my_wallet_balance()
--   4. request_withdrawal(bank_account_id)       the user submits a request
--   5. process_withdrawal(id, approve, reason)   the admin settles it
--   6. list_withdrawal_requests(...)             admin list with user details
--   7. notify_transaction(): withdrawal wording
--
-- Money: the request creates ONE debit transaction (reason 'withdrawal',
-- reference_type 'withdrawal') in status pending. Accepting it makes it
-- completed; rejecting it makes it rejected, and a rejected transaction no
-- longer counts, so the amount returns to the wallet without a second row.
-- ==============================================================================

-- 1. TRANSACTIONS -------------------------------------------------------------
ALTER TABLE public.transactions
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT;

COMMENT ON COLUMN public.transactions.rejection_reason IS
  'Why a withdrawal was rejected (status = rejected). Shown on the transaction card.';

-- 2. WITHDRAWAL REQUESTS ------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.withdrawal_status AS ENUM ('pending', 'completed', 'rejected');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

CREATE SEQUENCE IF NOT EXISTS public.withdrawal_request_number_seq;

CREATE TABLE IF NOT EXISTS public.withdrawal_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_number TEXT NOT NULL UNIQUE
    DEFAULT ('WD' || lpad(nextval('public.withdrawal_request_number_seq')::text, 6, '0')),
  user_id UUID NOT NULL REFERENCES public.users (id) ON DELETE CASCADE,
  amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
  currency TEXT NOT NULL DEFAULT 'usd',
  status public.withdrawal_status NOT NULL DEFAULT 'pending',
  rejection_reason TEXT,
  transaction_id UUID REFERENCES public.transactions (id) ON DELETE SET NULL,

  -- The bank account as it was when the request was made. The user can edit or
  -- delete the saved account later; the admin still pays the one they chose.
  bank_account_id UUID REFERENCES public.user_bank_accounts (id) ON DELETE SET NULL,
  account_holder TEXT NOT NULL,
  bank_name TEXT NOT NULL,
  branch TEXT,
  ifsc_code TEXT,
  account_number TEXT NOT NULL,

  processed_by UUID REFERENCES public.users (id) ON DELETE SET NULL,
  processed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT withdrawal_requests_rejection_reason CHECK (
    status <> 'rejected' OR btrim(COALESCE(rejection_reason, '')) <> ''
  )
);

-- One open request per user, enforced by the database.
CREATE UNIQUE INDEX IF NOT EXISTS idx_withdrawal_requests_one_pending
  ON public.withdrawal_requests (user_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_user_created
  ON public.withdrawal_requests (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_status_created
  ON public.withdrawal_requests (status, created_at DESC);

DROP TRIGGER IF EXISTS trg_withdrawal_requests_updated_at ON public.withdrawal_requests;
CREATE TRIGGER trg_withdrawal_requests_updated_at
BEFORE UPDATE ON public.withdrawal_requests
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- Users read their own requests. Nobody writes directly: the functions below do.
-- The admin panel reads through list_withdrawal_requests().
ALTER TABLE public.withdrawal_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own withdrawal requests" ON public.withdrawal_requests;
CREATE POLICY "Users can view their own withdrawal requests"
  ON public.withdrawal_requests FOR SELECT TO authenticated
  USING ((select auth.uid()) = user_id);

-- 3. WALLET BALANCE -----------------------------------------------------------
-- Completed booking credits minus completed booking debits, minus every
-- withdrawal that is pending (reserved) or completed (paid out). A rejected
-- withdrawal does not count, which is the refund.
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
           AND t.status IN ('pending', 'completed')
        THEN -t.amount
      ELSE 0
    END
  ), 0)::numeric(12, 2)
  FROM public.transactions t
  WHERE t.user_id = p_user_id;
$$;

REVOKE ALL ON FUNCTION public.wallet_balance_for(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wallet_balance_for(UUID) TO service_role;

CREATE OR REPLACE FUNCTION public.get_my_wallet_balance()
RETURNS NUMERIC
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT public.wallet_balance_for(auth.uid());
$$;

REVOKE ALL ON FUNCTION public.get_my_wallet_balance() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_wallet_balance() TO authenticated, service_role;

-- 4. REQUEST ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.request_withdrawal(p_bank_account_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_user public.users;
  v_account public.user_bank_accounts;
  v_min NUMERIC;
  v_balance NUMERIC;
  v_id UUID := gen_random_uuid();
  v_transaction_id UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
  END IF;

  -- Serialises a user's requests, so two taps cannot both pass the checks.
  SELECT * INTO v_user FROM public.users WHERE id = v_uid FOR UPDATE;

  IF NOT FOUND
     OR v_user.role NOT IN ('GUARD', 'COMPANY')
     OR v_user.status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'Your account cannot withdraw funds' USING ERRCODE = '42501';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.withdrawal_requests
    WHERE user_id = v_uid AND status = 'pending'
  ) THEN
    RAISE EXCEPTION 'You already have a pending withdrawal request. Please wait until your existing request is processed before submitting another withdrawal request.'
      USING ERRCODE = 'P0001';  -- not 23505: the apps replace that code's message
  END IF;

  SELECT * INTO v_account
  FROM public.user_bank_accounts
  WHERE id = p_bank_account_id AND user_id = v_uid;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Choose one of your bank accounts' USING ERRCODE = '22023';
  END IF;

  SELECT COALESCE(min_withdraw_amount, 0) INTO v_min FROM public.admin_settings LIMIT 1;
  v_balance := public.wallet_balance_for(v_uid);

  IF v_balance <= 0 OR v_balance < COALESCE(v_min, 0) THEN
    RAISE EXCEPTION 'Your wallet balance is below the minimum withdrawal amount'
      USING ERRCODE = '22023';
  END IF;

  -- The debit comes first: it is what reserves the money.
  INSERT INTO public.transactions (
    user_id, amount, type, status, title, reference_id, reference_type, reason, gateway
  )
  VALUES (
    v_uid, v_balance, 'debit', 'pending', 'Withdrawal request', v_id,
    'withdrawal', 'withdrawal', 'wallet'
  )
  RETURNING id INTO v_transaction_id;

  INSERT INTO public.withdrawal_requests (
    id, user_id, amount, transaction_id, bank_account_id,
    account_holder, bank_name, branch, ifsc_code, account_number
  )
  VALUES (
    v_id, v_uid, v_balance, v_transaction_id, v_account.id,
    v_account.account_holder, v_account.bank_name, v_account.branch,
    v_account.ifsc_code, v_account.account_number
  );

  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.request_withdrawal(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_withdrawal(UUID) TO authenticated, service_role;

-- 5. ACCEPT / REJECT ----------------------------------------------------------
CREATE OR REPLACE FUNCTION public.process_withdrawal(
  p_request_id UUID,
  p_approve BOOLEAN,
  p_reason TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_request public.withdrawal_requests;
  v_reason TEXT := NULLIF(btrim(COALESCE(p_reason, '')), '');
BEGIN
  IF NOT public.has_permission('WITHDRAWALS', 'UPDATE') THEN
    RAISE EXCEPTION 'You are not allowed to process withdrawals' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_request
  FROM public.withdrawal_requests
  WHERE id = p_request_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Withdrawal request not found' USING ERRCODE = 'P0002';
  END IF;

  IF v_request.status <> 'pending' THEN
    RAISE EXCEPTION 'This request was already processed' USING ERRCODE = 'P0001';
  END IF;

  IF NOT p_approve AND v_reason IS NULL THEN
    RAISE EXCEPTION 'A rejection reason is required' USING ERRCODE = '22023';
  END IF;

  UPDATE public.withdrawal_requests
  SET status = CASE WHEN p_approve THEN 'completed' ELSE 'rejected' END::public.withdrawal_status,
      rejection_reason = CASE WHEN p_approve THEN NULL ELSE v_reason END,
      processed_by = auth.uid(),
      processed_at = NOW()
  WHERE id = v_request.id;

  -- The transaction follows; its trigger notifies the user.
  UPDATE public.transactions
  SET status = CASE WHEN p_approve THEN 'completed' ELSE 'rejected' END::public.transaction_status,
      rejection_reason = CASE WHEN p_approve THEN NULL ELSE v_reason END
  WHERE id = v_request.transaction_id;
END;
$$;

REVOKE ALL ON FUNCTION public.process_withdrawal(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.process_withdrawal(UUID, BOOLEAN, TEXT) TO authenticated, service_role;

-- 6. ADMIN LIST ---------------------------------------------------------------
-- { "total": n, "items": [ { ...request, "user": { ... } } ] }, newest first.
-- p_search matches the request number or id, and the user's name, email or phone.
CREATE OR REPLACE FUNCTION public.list_withdrawal_requests(
  p_search TEXT DEFAULT NULL,
  p_status public.withdrawal_status DEFAULT NULL,
  p_from TIMESTAMPTZ DEFAULT NULL,
  p_to TIMESTAMPTZ DEFAULT NULL,
  p_limit INTEGER DEFAULT 10,
  p_offset INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
DECLARE
  v_search TEXT := NULLIF(btrim(COALESCE(p_search, '')), '');
  v_result JSONB;
BEGIN
  IF NOT public.has_permission('WITHDRAWALS', 'READ') THEN
    RAISE EXCEPTION 'You are not allowed to view withdrawals' USING ERRCODE = '42501';
  END IF;

  WITH filtered AS (
    SELECT w.*, u.name AS user_name, u.email AS user_email, u.phone_code AS user_phone_code,
           u.phone_number AS user_phone_number, u.role AS user_role,
           u.profile_image_url AS user_profile_image_url
    FROM public.withdrawal_requests w
    JOIN public.users u ON u.id = w.user_id
    WHERE (p_status IS NULL OR w.status = p_status)
      AND (p_from IS NULL OR w.created_at >= p_from)
      AND (p_to IS NULL OR w.created_at <= p_to)
      AND (
        v_search IS NULL
        OR w.request_number ILIKE '%' || v_search || '%'
        OR w.id::text ILIKE v_search || '%'
        OR u.name ILIKE '%' || v_search || '%'
        OR u.email ILIKE '%' || v_search || '%'
        OR (COALESCE(u.phone_code, '') || COALESCE(u.phone_number, '')) ILIKE '%' || v_search || '%'
      )
  ),
  page AS (
    SELECT * FROM filtered
    ORDER BY created_at DESC
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 10), 1), 100)
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  )
  SELECT jsonb_build_object(
    'total', (SELECT COUNT(*) FROM filtered),
    'items', COALESCE((
      SELECT jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'request_number', p.request_number,
          'user_id', p.user_id,
          'amount', p.amount,
          'currency', p.currency,
          'status', p.status,
          'rejection_reason', p.rejection_reason,
          'transaction_id', p.transaction_id,
          'account_holder', p.account_holder,
          'bank_name', p.bank_name,
          'branch', p.branch,
          'ifsc_code', p.ifsc_code,
          'account_number', p.account_number,
          'processed_at', p.processed_at,
          'created_at', p.created_at,
          'user', jsonb_build_object(
            'id', p.user_id,
            'name', p.user_name,
            'email', p.user_email,
            'phone_code', p.user_phone_code,
            'phone_number', p.user_phone_number,
            'role', p.user_role,
            'profile_image_url', p.user_profile_image_url
          )
        )
        ORDER BY p.created_at DESC
      )
      FROM page p
    ), '[]'::jsonb)
  ) INTO v_result;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.list_withdrawal_requests(TEXT, public.withdrawal_status, TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_withdrawal_requests(TEXT, public.withdrawal_status, TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, INTEGER) TO authenticated, service_role;

-- 7. NOTIFICATIONS ------------------------------------------------------------
-- Patched in place from the live definition (it has been changed more than once).
--   pending   "Withdrawal request submitted"
--   completed "Withdrawal approved"
--   rejected  "Withdrawal rejected", with the reason and the refund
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
    E'IF NEW.status = ''pending''::public.transaction_status THEN\n      v_title := ''Transaction pending'';',
    E'IF NEW.reason = ''withdrawal''::public.transaction_reason\n       AND NEW.status = ''pending''::public.transaction_status THEN\n      v_title := ''Withdrawal request submitted'';\n      v_body := ''Your withdrawal request of '' || v_amount || '' was submitted and is pending.'';\n    ELSIF NEW.reason = ''withdrawal''::public.transaction_reason\n       AND NEW.status = ''rejected''::public.transaction_status THEN\n      v_title := ''Withdrawal rejected'';\n      v_body := ''Your withdrawal request of '' || v_amount || '' was rejected''\n        || COALESCE('': '' || NULLIF(btrim(NEW.rejection_reason), ''''), '''')\n        || ''. The amount was credited back to your wallet.'';\n    ELSIF NEW.status = ''pending''::public.transaction_status THEN\n      v_title := ''Transaction pending'';'
  );
  IF v_patched = v_def THEN
    RAISE EXCEPTION 'notify_transaction(): pending branch not found';
  END IF;

  v_def := v_patched;
  v_patched := replace(
    v_def,
    E'v_title := ''Withdrawal completed'';\n          v_body := v_amount || '' was withdrawn from your wallet.'';',
    E'v_title := ''Withdrawal approved'';\n          v_body := ''Your withdrawal request of '' || v_amount || '' was approved and marked as completed.'';'
  );
  IF v_patched = v_def THEN
    RAISE EXCEPTION 'notify_transaction(): withdrawal branch not found';
  END IF;

  EXECUTE v_patched;
END;
$$;
