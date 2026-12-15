-- ==============================================================================
-- MIGRATION: Daily reminders before a membership expires
--
-- Runs daily via pg_cron (09:00 UTC, like the document expiry job) and uses the
-- same reminder window: admin_settings.remind_expiry_before (days).
--
-- For each user membership whose end date (UTC) is within that window:
--   * every day from (end date - remind days) up to the day before: "expires in N days"
--   * on the end date: "expires today"
--   * the day after the end date: "expired" (sent once)
-- One in-app (+ push, via the notifications trigger) notification per
-- membership per day to the member. Skipped when the user already has a newer
-- membership (they renewed) or the account is blocked / deleted.
-- ==============================================================================

-- 1. Notification type ---------------------------------------------------------
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'MEMBERSHIP_EXPIRY';

-- 2. Worker function -----------------------------------------------------------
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
    WHERE u.status NOT IN ('BLOCKED', 'DELETED')
      -- From the first reminder day to the day after the end date.
      AND v_today BETWEEN ((m.end_date AT TIME ZONE 'UTC')::date - v_remind_days)
                      AND ((m.end_date AT TIME ZONE 'UTC')::date + 1)
      -- Already renewed: a later membership exists.
      AND NOT EXISTS (
        SELECT 1 FROM public.user_memberships n
        WHERE n.user_id = m.user_id
          AND n.id <> m.id
          AND n.end_date > m.end_date
      )
      -- One reminder per membership per day.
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

-- 3. Schedule the daily job (09:00 UTC) ----------------------------------------
DO $$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA extensions;

  PERFORM cron.unschedule(jobid)
  FROM cron.job
  WHERE jobname = 'membership_expiry_daily_notifications';

  PERFORM cron.schedule(
    'membership_expiry_daily_notifications',
    '0 9 * * *',
    $cron$SELECT public.notify_expiring_and_expired_memberships();$cron$
  );
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'Could not schedule membership_expiry_daily_notifications via pg_cron: %', SQLERRM;
END $$;

NOTIFY pgrst, 'reload schema';
