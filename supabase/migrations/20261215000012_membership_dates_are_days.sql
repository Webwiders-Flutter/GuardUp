-- ==============================================================================
-- MIGRATION: Memberships are whole days, not moments
--
-- user_memberships.start_date / end_date become DATE on the UTC clock.
--   * end_date is the LAST day of the membership (inclusive): a membership
--     bought on 16 Dec runs 16 Dec .. 15 Jan.
--   * Active = start_date <= today AND end_date >= today (today in UTC).
--   * Existing rows keep their whole last day: end_date = the UTC date the old
--     end timestamp fell on.
--   * Upgrade quote / upgrade function work in days and return dates.
--   * Expiry reminders compare dates directly.
-- ==============================================================================

-- 1. Columns -------------------------------------------------------------------
ALTER TABLE public.user_memberships
  DROP CONSTRAINT IF EXISTS user_memberships_period_check;

ALTER TABLE public.user_memberships
  ALTER COLUMN start_date TYPE date USING (start_date AT TIME ZONE 'UTC')::date,
  ALTER COLUMN end_date TYPE date USING (end_date AT TIME ZONE 'UTC')::date;

ALTER TABLE public.user_memberships
  ADD CONSTRAINT user_memberships_period_check CHECK (end_date >= start_date);

COMMENT ON COLUMN public.user_memberships.start_date IS
  'First day of the membership (UTC date).';
COMMENT ON COLUMN public.user_memberships.end_date IS
  'Last day of the membership, inclusive (UTC date).';

-- 2. Upgrade quote -------------------------------------------------------------
DROP FUNCTION IF EXISTS public.get_membership_upgrade_quotes();
DROP FUNCTION IF EXISTS public.membership_upgrade_quote(uuid, uuid);

CREATE FUNCTION public.membership_upgrade_quote(p_user_id uuid, p_plan_id uuid)
RETURNS TABLE (
  membership_id uuid,
  plan_id uuid,
  charge numeric,
  credit numeric,
  remaining_days integer,
  new_start date,
  new_end date
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today date := (now() AT TIME ZONE 'UTC')::date;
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
    AND m.start_date <= v_today
    AND m.end_date >= v_today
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

  -- Both ends count.
  v_total_days := GREATEST(v_cur.end_date - v_cur.start_date + 1, 1);

  -- ============================ THE SWITCH ====================================
  -- 0 days left: the upgrade costs the full price and the month restarts today.
  v_remaining_days := 0;
  -- To credit the unused days of the current plan (and keep its dates), comment
  -- the line above and use this one (today still counts as a day left):
  -- v_remaining_days := LEAST(GREATEST(v_cur.end_date - v_today + 1, 0), v_total_days);
  -- ============================================================================

  -- Unused days of the current plan, at its own monthly price.
  v_credit := round(v_old_price * v_remaining_days / v_total_days, 2);

  RETURN QUERY SELECT
    v_cur.id,
    v_plan.id,
    GREATEST(v_plan.price_per_month - v_credit, 0)::numeric,
    v_credit,
    v_remaining_days,
    CASE WHEN v_remaining_days > 0 THEN v_cur.start_date ELSE v_today END,
    CASE WHEN v_remaining_days > 0
      THEN v_cur.end_date
      ELSE (v_today + interval '1 month')::date - 1
    END;
END;
$$;

REVOKE ALL ON FUNCTION public.membership_upgrade_quote(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.membership_upgrade_quote(uuid, uuid) TO service_role;

CREATE FUNCTION public.get_membership_upgrade_quotes()
RETURNS TABLE (
  membership_id uuid,
  plan_id uuid,
  charge numeric,
  credit numeric,
  remaining_days integer,
  new_start date,
  new_end date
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

-- 3. Upgrade -------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.upgrade_user_membership(uuid, uuid, uuid, numeric, timestamptz, timestamptz, text);

CREATE FUNCTION public.upgrade_user_membership(
  p_old_id uuid,
  p_user_id uuid,
  p_plan_id uuid,
  p_amount numeric,
  p_start date,
  p_end date,
  p_payment_intent_id text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_plan public.membership_plans%ROWTYPE;
  v_old public.user_memberships%ROWTYPE;
  v_old_ok boolean := false;
  v_start date := p_start;
  v_end date := p_end;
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
  v_old_ok := FOUND AND v_old.status = 'paid' AND v_old.end_date >= v_today;

  IF NOT v_old_ok THEN
    -- The membership expired or was already replaced while the customer paid:
    -- they still get what they paid for, as a fresh month from today.
    RAISE WARNING 'Upgrade payment % arrived for membership % which is no longer upgradable; creating a fresh membership',
      p_payment_intent_id, p_old_id;
    v_start := v_today;
    v_end := (v_today + interval '1 month')::date - 1;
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

REVOKE ALL ON FUNCTION public.upgrade_user_membership(uuid, uuid, uuid, numeric, date, date, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_user_membership(uuid, uuid, uuid, numeric, date, date, text)
  TO service_role;

-- 4. Expiry reminders on plain dates --------------------------------------------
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
      m.end_date AS end_day,
      COALESCE(NULLIF(btrim(m.plan_snapshot ->> 'name'), ''), 'membership') AS plan_name
    FROM public.user_memberships m
    JOIN public.users u ON u.id = m.user_id
    WHERE m.status = 'paid'
      AND u.status NOT IN ('BLOCKED', 'DELETED')
      AND v_today BETWEEN (m.end_date - v_remind_days)
                      AND (m.end_date + 1)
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
