-- ==============================================================================
-- MIGRATION: Daily cron job for document expiry / buffer notifications
--
-- Runs daily via pg_cron and checks public.user_documents where:
--   - is_lifetime = false
--   - valid_till IS NOT NULL
--   - status = 'APPROVED'
--   - CURRENT_DATE BETWEEN (valid_till - remind_expiry_before)
--                      AND (valid_till + extended_buffer_days)
--
-- Sends one in-app (+ push via notifications trigger) notification per
-- document per day to the document owner (users.id) or, for company-managed
-- bodyguards (user_id IS NULL), to the managing company's users.id.
-- ==============================================================================

-- 1. Extend public.notification_type enum --------------------------------------
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'DOCUMENT_EXPIRY';

-- 2. Cron worker function ------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notify_expiring_and_expired_documents()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_remind_days INTEGER := 2;
  v_buffer_days INTEGER := 0;
  v_today DATE := CURRENT_DATE;
  v_count INTEGER := 0;
  v_rec RECORD;
  v_recipient_id UUID;
  v_doc_label TEXT;
  v_event TEXT;
  v_title TEXT;
  v_body TEXT;
  v_days_diff INTEGER;
  v_buffer_left INTEGER;
BEGIN
  -- Read reminder & buffer settings (fall back to defaults 2 and 0).
  SELECT
    GREATEST(COALESCE(s.remind_expiry_before, 2), 0),
    GREATEST(COALESCE(s.extended_buffer_days, 0), 0)
  INTO v_remind_days, v_buffer_days
  FROM public.admin_settings s
  LIMIT 1;

  v_remind_days := COALESCE(v_remind_days, 2);
  v_buffer_days := COALESCE(v_buffer_days, 0);

  FOR v_rec IN
    SELECT
      d.id AS document_id,
      d.user_id,
      d.bodyguard_id,
      d.document_type_id,
      d.valid_till,
      COALESCE(
        NULLIF(btrim(dt.name), ''),
        NULLIF(btrim(d.file_name), ''),
        'Your document'
      ) AS doc_name,
      u.status AS user_status,
      b.name AS bodyguard_name,
      b.is_active AS bodyguard_is_active,
      c.user_id AS company_user_id,
      cu.status AS company_user_status
    FROM public.user_documents d
    LEFT JOIN public.document_types dt ON dt.id = d.document_type_id
    LEFT JOIN public.users u ON u.id = d.user_id
    LEFT JOIN public.bodyguards b ON b.id = d.bodyguard_id
    LEFT JOIN public.companies c ON c.id = b.company_id
    LEFT JOIN public.users cu ON cu.id = c.user_id
    WHERE d.is_lifetime = false
      AND d.valid_till IS NOT NULL
      AND d.status = 'APPROVED'
      AND v_today BETWEEN (d.valid_till - v_remind_days)
                      AND (d.valid_till + v_buffer_days)
  LOOP
    -- Resolve recipient user_id and verify account is not blocked/deleted.
    IF v_rec.user_id IS NOT NULL THEN
      IF v_rec.user_status IN ('BLOCKED', 'DELETED') THEN
        CONTINUE;
      END IF;
      v_recipient_id := v_rec.user_id;
      v_doc_label := v_rec.doc_name;
    ELSIF v_rec.bodyguard_id IS NOT NULL THEN
      IF v_rec.company_user_id IS NULL
         OR NOT COALESCE(v_rec.bodyguard_is_active, false)
         OR v_rec.company_user_status IN ('BLOCKED', 'DELETED') THEN
        CONTINUE;
      END IF;
      v_recipient_id := v_rec.company_user_id;
      v_doc_label := CASE
        WHEN NULLIF(btrim(v_rec.bodyguard_name), '') IS NOT NULL THEN
          v_rec.doc_name || ' for ' || btrim(v_rec.bodyguard_name)
        ELSE
          v_rec.doc_name
      END;
    ELSE
      CONTINUE;
    END IF;

    -- Avoid sending duplicate reminders for the same document on the same day.
    IF EXISTS (
      SELECT 1
      FROM public.notifications n
      WHERE n.user_id = v_recipient_id
        AND n.type = 'DOCUMENT_EXPIRY'::public.notification_type
        AND n.data->>'document_id' = v_rec.document_id::text
        AND n.created_at::date = v_today
    ) THEN
      CONTINUE;
    END IF;

    v_days_diff := v_rec.valid_till - v_today;

    IF v_days_diff > 0 THEN
      -- About to expire (valid_till - remind_days .. valid_till - 1)
      v_event := 'DOCUMENT_EXPIRING_SOON';
      v_title := 'Document expiring soon';
      v_body := v_doc_label || ' expires in ' || v_days_diff || ' day'
        || CASE WHEN v_days_diff = 1 THEN '' ELSE 's' END
        || ' (on ' || to_char(v_rec.valid_till, 'DD Mon YYYY')
        || '). Please resubmit before expiry.';
    ELSIF v_days_diff = 0 THEN
      -- Expires today
      v_event := 'DOCUMENT_EXPIRED';
      v_title := 'Document expired today';
      v_body := CASE
        WHEN v_buffer_days > 0 THEN
          v_doc_label || ' expired today. You have ' || v_buffer_days
            || ' buffer day' || CASE WHEN v_buffer_days = 1 THEN '' ELSE 's' END
            || ' to resubmit it.'
        ELSE
          v_doc_label || ' expired today. Please resubmit it immediately.'
      END;
    ELSE
      -- Expired and within buffer window (valid_till + 1 .. valid_till + buffer)
      v_buffer_left := (v_rec.valid_till + v_buffer_days) - v_today;
      v_event := 'DOCUMENT_EXPIRED_BUFFER';
      v_title := CASE
        WHEN v_buffer_left = 0 THEN 'Final day to resubmit expired document'
        ELSE 'Expired document grace period'
      END;
      v_body := CASE
        WHEN v_buffer_left = 0 THEN
          v_doc_label || ' is on its final buffer day. Resubmit today to avoid account restrictions.'
        ELSE
          v_doc_label || ' expired on ' || to_char(v_rec.valid_till, 'DD Mon YYYY')
            || '. ' || v_buffer_left || ' buffer day'
            || CASE WHEN v_buffer_left = 1 THEN '' ELSE 's' END
            || ' remaining to resubmit.'
      END;
    END IF;

    BEGIN
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (
        v_recipient_id,
        'DOCUMENT_EXPIRY'::public.notification_type,
        v_title,
        v_body,
        jsonb_build_object(
          'event', v_event,
          'document_id', v_rec.document_id,
          'document_type_id', v_rec.document_type_id,
          'bodyguard_id', v_rec.bodyguard_id,
          'valid_till', v_rec.valid_till,
          'days_remaining', v_days_diff
        )
      );
      v_count := v_count + 1;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'Document expiry notification failed for document %: %',
        v_rec.document_id, SQLERRM;
    END;
  END LOOP;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_expiring_and_expired_documents() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.notify_expiring_and_expired_documents() TO service_role;

-- 3. Schedule daily pg_cron job (09:00 UTC) ------------------------------------
DO $$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA extensions;

  PERFORM cron.unschedule(jobid)
  FROM cron.job
  WHERE jobname = 'document_expiry_daily_notifications';

  PERFORM cron.schedule(
    'document_expiry_daily_notifications',
    '0 9 * * *',
    $cron$SELECT public.notify_expiring_and_expired_documents();$cron$
  );
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'Could not schedule document_expiry_daily_notifications via pg_cron: %', SQLERRM;
END $$;

NOTIFY pgrst, 'reload schema';
