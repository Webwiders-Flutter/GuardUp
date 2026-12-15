-- ==============================================================================
-- MIGRATION: Transactions for membership purchases
--
-- A new row in public.user_memberships (inserted by the stripe-webhook edge
-- function after a successful payment) creates two transactions:
--   * a completed DEBIT for the buyer, and
--   * a completed CREDIT for the admin account, which counts as admin earnings
--     (see get_admin_total_earnings()).
--
-- Also adds user_memberships.payment_intent_id so a webhook that is delivered
-- twice cannot create a second membership.
-- ==============================================================================

ALTER TABLE public.user_memberships
  ADD COLUMN IF NOT EXISTS payment_intent_id text NULL;

COMMENT ON COLUMN public.user_memberships.payment_intent_id IS
  'Stripe PaymentIntent that paid for this membership. NULL for memberships created by an admin.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_user_memberships_payment_intent_id
  ON public.user_memberships (payment_intent_id)
  WHERE payment_intent_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.handle_user_membership_created()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID;
  v_title TEXT;
  v_gateway TEXT;
BEGIN
  -- Nothing was paid, so there is nothing to record.
  IF NEW.amount <= 0 THEN
    RETURN NEW;
  END IF;

  v_title := 'Membership: ' || COALESCE(NULLIF(btrim(NEW.plan_snapshot ->> 'name'), ''), 'Plan');
  v_gateway := CASE WHEN NEW.payment_intent_id IS NOT NULL THEN 'stripe' ELSE NULL END;

  -- 1. The buyer's payment.
  INSERT INTO public.transactions (
    user_id, amount, type, status, reason, title,
    reference_id, reference_type, gateway, gateway_id
  )
  SELECT
    NEW.user_id,
    NEW.amount,
    'debit'::public.transaction_type,
    'completed'::public.transaction_status,
    'membership_payment'::public.transaction_reason,
    v_title,
    NEW.id,
    'membership'::public.transaction_reference_type,
    v_gateway,
    NEW.payment_intent_id
  WHERE NOT EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.reference_type = 'membership'::public.transaction_reference_type
      AND t.reference_id = NEW.id
      AND t.type = 'debit'::public.transaction_type
  );

  -- 2. The admin's earning.
  SELECT u.id
  INTO v_admin_id
  FROM public.users u
  WHERE u.role = 'ADMIN'
    AND u.status <> 'DELETED'
  ORDER BY u.created_at ASC
  LIMIT 1;

  IF v_admin_id IS NOT NULL THEN
    INSERT INTO public.transactions (
      user_id, amount, type, status, reason, title,
      reference_id, reference_type, gateway, gateway_id
    )
    SELECT
      v_admin_id,
      NEW.amount,
      'credit'::public.transaction_type,
      'completed'::public.transaction_status,
      'membership_payment'::public.transaction_reason,
      v_title,
      NEW.id,
      'membership'::public.transaction_reference_type,
      v_gateway,
      NEW.payment_intent_id
    WHERE NOT EXISTS (
      SELECT 1 FROM public.transactions t
      WHERE t.reference_type = 'membership'::public.transaction_reference_type
        AND t.reference_id = NEW.id
        AND t.type = 'credit'::public.transaction_type
    );
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_user_membership_created ON public.user_memberships;
CREATE TRIGGER on_user_membership_created
AFTER INSERT ON public.user_memberships
FOR EACH ROW
EXECUTE FUNCTION public.handle_user_membership_created();

NOTIFY pgrst, 'reload schema';
