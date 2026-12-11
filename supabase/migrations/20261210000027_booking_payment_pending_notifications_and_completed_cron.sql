-- ==============================================================================
-- MIGRATION: Skip notifications for PAYMENT_PENDING bookings and mark
--            CONFIRMED bookings as COMPLETED in the hourly cron job once their
--            last slot has ended.
-- ==============================================================================

-- 1. Backfill any existing confirmed bookings whose last slot has ended --------
WITH finished_bookings AS (
  SELECT b.id
  FROM public.bookings b
  JOIN public.booking_slots s ON s.booking_id = b.id
  WHERE b.status = 'CONFIRMED'::public.booking_status
  GROUP BY b.id
  HAVING MAX(s.end_date + s.end_time) <= (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')
)
UPDATE public.bookings b
SET
  status = 'COMPLETED'::public.booking_status,
  updated_at = NOW()
FROM finished_bookings f
WHERE b.id = f.id;

-- 2. Update handle_booking_notifications() -------------------------------------
CREATE OR REPLACE FUNCTION public.handle_booking_notifications()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking_number TEXT;
  v_customer_name TEXT;
  v_customer_active BOOLEAN := false;
  v_provider_user_ids UUID[] := '{}';
  v_type public.notification_type;
  v_title TEXT;
  v_body TEXT;
  v_event TEXT;
  v_reason TEXT;
  v_data JSONB;
  v_notify_customer BOOLEAN := false;
  v_notify_provider BOOLEAN := false;
  v_recipient_id UUID;
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  -- Never send notifications while a booking is awaiting initial payment.
  IF NEW.status = 'PAYMENT_PENDING'::public.booking_status THEN
    RETURN NEW;
  END IF;

  BEGIN
    v_booking_number := COALESCE(NULLIF(btrim(NEW.booking_number), ''), NEW.id::text);

    SELECT
      (u.status <> 'DELETED'),
      COALESCE(NULLIF(btrim(u.name), ''), 'Customer')
    INTO v_customer_active, v_customer_name
    FROM public.users u
    WHERE u.id = NEW.customer_id;

    IF NEW.company_id IS NOT NULL THEN
      SELECT ARRAY_AGG(c.user_id)
      INTO v_provider_user_ids
      FROM public.companies c
      JOIN public.users u ON u.id = c.user_id
      WHERE c.id = NEW.company_id
        AND u.status <> 'DELETED';
    ELSE
      SELECT ARRAY_AGG(DISTINCT b.user_id)
      INTO v_provider_user_ids
      FROM public.bodyguards b
      JOIN public.users u ON u.id = b.user_id
      WHERE b.id = ANY(NEW.bodyguard_ids)
        AND b.user_id IS NOT NULL
        AND u.status <> 'DELETED';
    END IF;

    v_provider_user_ids := COALESCE(v_provider_user_ids, '{}');

    IF TG_OP = 'INSERT' THEN
      v_event := 'BOOKING_CREATED';
      v_type := 'BOOKING_CREATED'::public.notification_type;
      v_title := 'New booking request';
      v_body := v_customer_name || ' requested booking ' || v_booking_number || '.';
      v_notify_provider := true;
    ELSE
      CASE NEW.status::text
        WHEN 'CONFIRMED' THEN
          v_event := 'BOOKING_CONFIRMED';
          v_type := 'BOOKING_CONFIRMED'::public.notification_type;
          v_title := 'Booking confirmed';
          v_body := 'Your booking ' || v_booking_number || ' has been confirmed.';
          v_notify_customer := true;

        WHEN 'REJECTED' THEN
          v_event := 'BOOKING_REJECTED';
          v_type := 'BOOKING_REJECTED'::public.notification_type;
          v_title := 'Booking rejected';
          v_reason := NULLIF(btrim(COALESCE(NEW.rejection_reason, '')), '');
          v_body := CASE
            WHEN v_reason IS NOT NULL THEN
              'Your booking ' || v_booking_number || ' was rejected: ' || v_reason
            ELSE
              'Your booking ' || v_booking_number || ' was rejected.'
          END;
          v_notify_customer := true;

        WHEN 'CANCELLED' THEN
          v_event := 'BOOKING_CANCELLED';
          v_type := 'BOOKING_CANCELLED'::public.notification_type;
          v_title := 'Booking cancelled';
          v_reason := NULLIF(btrim(COALESCE(NEW.cancellation_reason, '')), '');
          v_body := CASE
            WHEN v_reason IS NOT NULL THEN
              'Booking ' || v_booking_number || ' was cancelled: ' || v_reason
            ELSE
              'Booking ' || v_booking_number || ' was cancelled.'
          END;

          IF NEW.cancelled_by IS NOT NULL AND NEW.cancelled_by = NEW.customer_id THEN
            v_notify_provider := true;
          ELSIF NEW.cancelled_by IS NOT NULL AND NEW.cancelled_by = ANY(v_provider_user_ids) THEN
            v_notify_customer := true;
          ELSE
            v_notify_customer := true;
            v_notify_provider := true;
          END IF;

        WHEN 'EXPIRED' THEN
          v_event := 'BOOKING_EXPIRED';
          v_type := 'BOOKING_EXPIRED'::public.notification_type;
          v_title := 'Booking expired';
          v_body := 'Your booking ' || v_booking_number || ' expired because it was not accepted in time.';
          v_notify_customer := true;

        WHEN 'PENDING' THEN
          v_event := 'BOOKING_CREATED';
          v_type := 'BOOKING_CREATED'::public.notification_type;
          v_title := 'New booking request';
          v_body := v_customer_name || ' requested booking ' || v_booking_number || '.';
          v_notify_provider := true;

        WHEN 'COMPLETED' THEN
          NULL;
      END CASE;
    END IF;

    v_data := jsonb_build_object(
      'event', v_event,
      'booking_id', NEW.id,
      'booking_number', v_booking_number,
      'status', NEW.status::text
    );

    IF v_notify_customer AND COALESCE(v_customer_active, false) THEN
      INSERT INTO public.notifications (user_id, title, body, type, data)
      VALUES (NEW.customer_id, v_title, v_body, v_type, v_data);
    END IF;

    IF v_notify_provider THEN
      FOREACH v_recipient_id IN ARRAY v_provider_user_ids LOOP
        INSERT INTO public.notifications (user_id, title, body, type, data)
        VALUES (v_recipient_id, v_title, v_body, v_type, v_data);
      END LOOP;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'handle_booking_notifications failed for booking %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

-- 3. Update hourly cron function: expire PENDING & complete finished CONFIRMED
CREATE OR REPLACE FUNCTION public.process_pending_booking_expiries()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_reminder_hours INTEGER := 2;
  v_now TIMESTAMP;
  v_processed INTEGER := 0;
  v_completed INTEGER := 0;
  v_rec RECORD;
  v_provider_user_ids UUID[];
  v_recipient_id UUID;
  v_booking_number TEXT;
BEGIN
  SELECT COALESCE(booking_expiry_reminder_hours, 2)
  INTO v_reminder_hours
  FROM public.admin_settings
  LIMIT 1;

  v_now := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata');

  -- A. Expire PENDING bookings whose earliest slot has started/passed
  WITH due_bookings AS (
    SELECT b.id
    FROM public.bookings b
    JOIN public.booking_slots s ON s.booking_id = b.id
    WHERE b.status = 'PENDING'::public.booking_status
    GROUP BY b.id
    HAVING MIN(s.start_date + s.start_time) <= v_now
  )
  UPDATE public.bookings b
  SET
    status = 'EXPIRED'::public.booking_status,
    updated_at = NOW()
  FROM due_bookings d
  WHERE b.id = d.id;

  GET DIAGNOSTICS v_processed = ROW_COUNT;

  -- B. Send reminder for PENDING bookings within booking_expiry_reminder_hours
  IF v_reminder_hours > 0 THEN
    FOR v_rec IN
      SELECT
        b.id,
        b.booking_number,
        b.company_id,
        b.bodyguard_ids,
        MIN(s.start_date + s.start_time) AS earliest_start
      FROM public.bookings b
      JOIN public.booking_slots s ON s.booking_id = b.id
      WHERE b.status = 'PENDING'::public.booking_status
        AND b.expiry_reminder_sent_at IS NULL
      GROUP BY b.id, b.booking_number, b.company_id, b.bodyguard_ids
      HAVING MIN(s.start_date + s.start_time) > v_now
         AND MIN(s.start_date + s.start_time) <= v_now + make_interval(hours => v_reminder_hours)
    LOOP
      BEGIN
        v_booking_number := COALESCE(NULLIF(btrim(v_rec.booking_number), ''), v_rec.id::text);
        v_provider_user_ids := '{}';

        IF v_rec.company_id IS NOT NULL THEN
          SELECT ARRAY_AGG(c.user_id)
          INTO v_provider_user_ids
          FROM public.companies c
          JOIN public.users u ON u.id = c.user_id
          WHERE c.id = v_rec.company_id
            AND u.status <> 'DELETED';
        ELSE
          SELECT ARRAY_AGG(DISTINCT bg.user_id)
          INTO v_provider_user_ids
          FROM public.bodyguards bg
          JOIN public.users u ON u.id = bg.user_id
          WHERE bg.id = ANY(v_rec.bodyguard_ids)
            AND bg.user_id IS NOT NULL
            AND u.status <> 'DELETED';
        END IF;

        FOREACH v_recipient_id IN ARRAY COALESCE(v_provider_user_ids, '{}') LOOP
          INSERT INTO public.notifications (user_id, title, body, type, data)
          VALUES (
            v_recipient_id,
            'Booking expiring soon',
            'Booking ' || v_booking_number || ' starts soon. Accept it before it expires.',
            'BOOKING_EXPIRY_REMINDER'::public.notification_type,
            jsonb_build_object(
              'event', 'BOOKING_EXPIRY_REMINDER',
              'booking_id', v_rec.id,
              'booking_number', v_booking_number,
              'status', 'PENDING'
            )
          );
        END LOOP;

        UPDATE public.bookings
        SET expiry_reminder_sent_at = NOW()
        WHERE id = v_rec.id;
      EXCEPTION WHEN OTHERS THEN
        RAISE WARNING 'Expiry reminder failed for booking %: %', v_rec.id, SQLERRM;
      END;
    END LOOP;
  END IF;

  -- C. Mark CONFIRMED bookings as COMPLETED once their last slot has ended
  WITH finished_bookings AS (
    SELECT b.id
    FROM public.bookings b
    JOIN public.booking_slots s ON s.booking_id = b.id
    WHERE b.status = 'CONFIRMED'::public.booking_status
    GROUP BY b.id
    HAVING MAX(s.end_date + s.end_time) <= v_now
  )
  UPDATE public.bookings b
  SET
    status = 'COMPLETED'::public.booking_status,
    updated_at = NOW()
  FROM finished_bookings f
  WHERE b.id = f.id;

  GET DIAGNOSTICS v_completed = ROW_COUNT;

  RETURN v_processed + v_completed;
END;
$$;
