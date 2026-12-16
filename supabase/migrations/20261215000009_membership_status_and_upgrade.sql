-- ==============================================================================
-- MIGRATION: Membership status + upgrading to a higher plan
--
-- 1. user_memberships.status ('paid' | 'upgraded' | 'refunded') and replaced_by.
--    A membership that is "current" is one with status = 'paid' that has
--    started and not ended.
-- 2. membership_upgrade_quote(user, plan): what an upgrade costs (service role).
-- 3. get_membership_upgrade_quotes(): the same for every plan, for the caller.
-- 4. upgrade_user_membership(...): marks the old row 'upgraded' and inserts the
--    new 'paid' row in one transaction. The insert trigger records the
--    buyer's debit and the admin's credit, as for any purchase.
-- 5. The daily expiry reminders only look at 'paid' memberships.
-- ==============================================================================

-- 1. Status --------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.user_membership_status AS ENUM ('paid', 'upgraded', 'refunded');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE public.user_memberships
  ADD COLUMN IF NOT EXISTS status public.user_membership_status NOT NULL DEFAULT 'paid',
  ADD COLUMN IF NOT EXISTS replaced_by uuid NULL
    REFERENCES public.user_memberships (id) ON DELETE SET NULL;

COMMENT ON COLUMN public.user_memberships.status IS
  'paid = usable (while within start/end), upgraded = replaced by a higher plan (see replaced_by), refunded = no longer valid.';
COMMENT ON COLUMN public.user_memberships.replaced_by IS
  'The membership that replaced this one when it was upgraded.';

CREATE INDEX IF NOT EXISTS idx_user_memberships_user_status_end_date
  ON public.user_memberships USING btree (user_id, status, end_date DESC);

-- 2. Quote (internal) ----------------------------------------------------------
CREATE OR REPLACE FUNCTION public.membership_upgrade_quote(p_user_id uuid, p_plan_id uuid)
RETURNS TABLE (
  membership_id uuid,
  plan_id uuid,
  charge numeric,
  credit numeric,
  remaining_days integer,
  new_start timestamptz,
  new_end timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := now();
  v_cur public.user_memberships%ROWTYPE;
  v_plan public.membership_plans%ROWTYPE;
  v_old_price numeric;
  v_total_days integer;
  v_remaining_days integer;
  v_credit numeric;
BEGIN
  SELECT m.* INTO v_cur
  FROM public.user_memberships m
  WHERE m.user_id = p_user_id
    AND m.status = 'paid'
    AND m.start_date <= v_now
    AND m.end_date > v_now
  ORDER BY m.end_date DESC
  LIMIT 1;
  IF NOT FOUND THEN RETURN; END IF;

  SELECT p.* INTO v_plan
  FROM public.membership_plans p
  WHERE p.id = p_plan_id AND p.is_active;
  IF NOT FOUND THEN RETURN; END IF;

  -- Only a plan that costs more per month is an upgrade.
  v_old_price := COALESCE((v_cur.plan_snapshot ->> 'price_per_month')::numeric, 0);
  IF v_plan.price_per_month <= v_old_price THEN RETURN; END IF;

  v_total_days := GREATEST(
    ceil(extract(epoch FROM (v_cur.end_date - v_cur.start_date)) / 86400)::integer,
    1
  );

  -- ============================ THE SWITCH ====================================
  -- 0 days left: the upgrade costs the full price and the month restarts now.
  v_remaining_days := 0;
  -- To credit the unused days of the current plan (and keep its dates), comment
  -- the line above and use this one:
  -- v_remaining_days := LEAST(GREATEST(ceil(extract(epoch FROM (v_cur.end_date - v_now)) / 86400)::integer, 0), v_total_days);
  -- ============================================================================

  -- Unused days of the current plan, at its own monthly price.
  v_credit := round(v_old_price * v_remaining_days / v_total_days, 2);

  RETURN QUERY SELECT
    v_cur.id,
    v_plan.id,
    GREATEST(v_plan.price_per_month - v_credit, 0)::numeric,
    v_credit,
    v_remaining_days,
    CASE WHEN v_remaining_days > 0 THEN v_cur.start_date ELSE v_now END,
    CASE WHEN v_remaining_days > 0 THEN v_cur.end_date ELSE v_now + interval '1 month' END;
END;
$$;

REVOKE ALL ON FUNCTION public.membership_upgrade_quote(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.membership_upgrade_quote(uuid, uuid) TO service_role;

-- 3. Quotes for the signed-in user ----------------------------------------------
CREATE OR REPLACE FUNCTION public.get_membership_upgrade_quotes()
RETURNS TABLE (
  membership_id uuid,
  plan_id uuid,
  charge numeric,
  credit numeric,
  remaining_days integer,
  new_start timestamptz,
  new_end timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT q.membership_id, q.plan_id, q.charge, q.credit, q.remaining_days, q.new_start, q.new_end
  FROM public.membership_plans p
  CROSS JOIN LATERAL public.membership_upgrade_quote(auth.uid(), p.id) q
  WHERE p.is_active;
$$;

REVOKE ALL ON FUNCTION public.get_membership_upgrade_quotes() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_membership_upgrade_quotes() TO authenticated, service_role;

-- 4. Upgrade -------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.upgrade_user_membership(
  p_old_id uuid,
  p_user_id uuid,
  p_plan_id uuid,
  p_amount numeric,
  p_start timestamptz,
  p_end timestamptz,
  p_payment_intent_id text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_plan public.membership_plans%ROWTYPE;
  v_old public.user_memberships%ROWTYPE;
  v_old_ok boolean := false;
  v_start timestamptz := p_start;
  v_end timestamptz := p_end;
  v_new_id uuid;
BEGIN
  -- A repeated webhook delivery returns the membership it already made.
  SELECT m.id INTO v_new_id
  FROM public.user_memberships m
  WHERE m.payment_intent_id = p_payment_intent_id;
  IF FOUND THEN RETURN v_new_id; END IF;

  SELECT p.* INTO v_plan FROM public.membership_plans p WHERE p.id = p_plan_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Membership plan % not found', p_plan_id;
  END IF;

  SELECT m.* INTO v_old
  FROM public.user_memberships m
  WHERE m.id = p_old_id AND m.user_id = p_user_id
  FOR UPDATE;
  v_old_ok := FOUND AND v_old.status = 'paid' AND v_old.end_date > now();

  IF NOT v_old_ok THEN
    -- The membership expired or was already replaced while the customer paid:
    -- they still get what they paid for, as a fresh month from now.
    RAISE WARNING 'Upgrade payment % arrived for membership % which is no longer upgradable; creating a fresh membership',
      p_payment_intent_id, p_old_id;
    v_start := now();
    v_end := now() + interval '1 month';
  END IF;

  INSERT INTO public.user_memberships (
    user_id, plan_id, amount, start_date, end_date, plan_snapshot, payment_intent_id, status
  )
  VALUES (
    p_user_id, v_plan.id, p_amount, v_start, v_end, to_jsonb(v_plan), p_payment_intent_id, 'paid'
  )
  RETURNING id INTO v_new_id;

  IF v_old_ok THEN
    UPDATE public.user_memberships
    SET status = 'upgraded', replaced_by = v_new_id
    WHERE id = v_old.id;
  END IF;

  RETURN v_new_id;
END;
$$;

REVOKE ALL ON FUNCTION public.upgrade_user_membership(uuid, uuid, uuid, numeric, timestamptz, timestamptz, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_user_membership(uuid, uuid, uuid, numeric, timestamptz, timestamptz, text)
  TO service_role;

-- 5. Expiry reminders: only 'paid' memberships ---------------------------------
CREATE OR REPLACE FUNCTION public.notify_expiring_and_expired_memberships()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_remind_days INTEGER := 2;
  v_today DATE := (now() AT TIME ZONE 'UTC')::date;
  v_count INTEGER := 0;
  v_rec RECORD;
  v_event TEXT;
  v_title TEXT;
  v_body TEXT;
  v_days_diff INTEGER;
  v_plan TEXT;
BEGIN
  SELECT GREATEST(COALESCE(s.remind_expiry_before, 2), 0)
  INTO v_remind_days
  FROM public.admin_settings s
  LIMIT 1;

  v_remind_days := COALESCE(v_remind_days, 2);

  FOR v_rec IN
    SELECT
      m.id AS membership_id,
      m.user_id,
      m.plan_id,
      (m.end_date AT TIME ZONE 'UTC')::date AS end_day,
      COALESCE(NULLIF(btrim(m.plan_snapshot ->> 'name'), ''), 'membership') AS plan_name
    FROM public.user_memberships m
    JOIN public.users u ON u.id = m.user_id
    WHERE m.status = 'paid'
      AND u.status NOT IN ('BLOCKED', 'DELETED')
      AND v_today BETWEEN ((m.end_date AT TIME ZONE 'UTC')::date - v_remind_days)
                      AND ((m.end_date AT TIME ZONE 'UTC')::date + 1)
      -- Already renewed: a later paid membership exists.
      AND NOT EXISTS (
        SELECT 1 FROM public.user_memberships n
        WHERE n.user_id = m.user_id
          AND n.id <> m.id
          AND n.status = 'paid'
          AND n.end_date > m.end_date
      )
      AND NOT EXISTS (
        SELECT 1 FROM public.notifications nt
        WHERE nt.user_id = m.user_id
          AND nt.type = 'MEMBERSHIP_EXPIRY'::public.notification_type
          AND nt.data ->> 'membership_id' = m.id::text
          AND nt.created_at::date = v_today
      )
  LOOP
    v_days_diff := v_rec.end_day - v_today;
    v_plan := v_rec.plan_name;

    IF v_days_diff > 0 THEN
      v_event := 'MEMBERSHIP_EXPIRING_SOON';
      v_title := 'Membership expiring soon';
      v_body := 'Your ' || v_plan || ' membership expires in ' || v_days_diff
        || ' day' || CASE WHEN v_days_diff = 1 THEN '' ELSE 's' END
        || ' (on ' || to_char(v_rec.end_day, 'DD Mon YYYY')
        || '). Renew to keep your booking discount.';
    ELSIF v_days_diff = 0 THEN
      v_event := 'MEMBERSHIP_EXPIRES_TODAY';
      v_title := 'Membership expires today';
      v_body := 'Your ' || v_plan
        || ' membership expires today. Renew to keep your booking discount.';
    ELSE
      v_event := 'MEMBERSHIP_EXPIRED';
      v_title := 'Membership expired';
      v_body := 'Your ' || v_plan || ' membership expired on '
        || to_char(v_rec.end_day, 'DD Mon YYYY')
        || '. Purchase a plan to get your booking discount back.';
    END IF;

    BEGIN
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (
        v_rec.user_id,
        'MEMBERSHIP_EXPIRY'::public.notification_type,
        v_title,
        v_body,
        jsonb_build_object(
          'event', v_event,
          'membership_id', v_rec.membership_id,
          'plan_id', v_rec.plan_id,
          'valid_till', v_rec.end_day,
          'days_remaining', v_days_diff
        )
      );
      v_count := v_count + 1;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'Membership expiry notification failed for membership %: %',
        v_rec.membership_id, SQLERRM;
    END;
  END LOOP;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_expiring_and_expired_memberships()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notify_expiring_and_expired_memberships() TO service_role;

NOTIFY pgrst, 'reload schema';
