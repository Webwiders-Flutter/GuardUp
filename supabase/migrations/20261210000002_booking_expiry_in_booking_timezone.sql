-- ==============================================================================
-- MIGRATION: Pending booking expiry and reminders in the booking's time zone
--
-- Replaces the fixed Asia/Kolkata clock of 20261202000004 with bookings.timezone.
-- Otherwise unchanged; the hourly cron job keeps calling the same function.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.process_pending_booking_expiries()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_reminder_hours INTEGER := 2;
  v_processed INTEGER := 0;
  v_rec RECORD;
  v_provider_user_ids UUID[];
  v_recipient_id UUID;
  v_booking_number TEXT;
BEGIN
  SELECT COALESCE(booking_expiry_reminder_hours, 2)
  INTO v_reminder_hours
  FROM public.admin_settings
  LIMIT 1;

  -- A. Expire PENDING bookings whose earliest slot has started/passed
  WITH due_bookings AS (
    SELECT b.id
    FROM public.bookings b
    JOIN public.booking_slots s ON s.booking_id = b.id
    WHERE b.status = 'PENDING'::public.booking_status
    GROUP BY b.id
    HAVING MIN((s.start_date + s.start_time) AT TIME ZONE b.timezone) <= NOW()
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
      HAVING MIN((s.start_date + s.start_time) AT TIME ZONE b.timezone) > NOW()
         AND MIN((s.start_date + s.start_time) AT TIME ZONE b.timezone)
             <= NOW() + make_interval(hours => v_reminder_hours)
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
              'earliest_start', v_rec.earliest_start
            )
          );
        END LOOP;

        UPDATE public.bookings
        SET expiry_reminder_sent_at = NOW()
        WHERE id = v_rec.id;

        v_processed := v_processed + 1;
      EXCEPTION WHEN OTHERS THEN
        RAISE WARNING 'Booking expiry reminder failed for booking %: %', v_rec.id, SQLERRM;
      END;
    END LOOP;
  END IF;

  RETURN v_processed;
END;
$$;

REVOKE ALL ON FUNCTION public.process_pending_booking_expiries()
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.process_pending_booking_expiries() TO service_role;
