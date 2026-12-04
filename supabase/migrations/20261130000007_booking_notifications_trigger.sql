-- ==============================================================================
-- MIGRATION: Booking creation & status-change notifications trigger
--
-- Whenever a row is inserted into public.bookings or its status changes:
--   - Inserts an in-app notification row into public.notifications for the
--     appropriate party (which in turn triggers push delivery via
--     20261117000012_notification_push_trigger.sql).
--
-- Recipient resolution:
--   - Provider: if booking.company_id IS NOT NULL -> company's user_id;
--               otherwise -> bodyguard(s)' user_id from bodyguard_ids.
--   - Customer: booking.customer_id (which is public.users.id).
--
-- Events:
--   - INSERT (new booking)           -> notifies provider  (BOOKING_CREATED)
--   - UPDATE status -> CONFIRMED     -> notifies customer  (BOOKING_CONFIRMED)
--   - UPDATE status -> REJECTED      -> notifies customer  (BOOKING_REJECTED)
--   - UPDATE status -> CANCELLED     -> notifies provider when cancelled by
--                                       customer; notifies customer when
--                                       cancelled by provider/admin; notifies
--                                       both if cancelled_by is NULL/admin.
--   - UPDATE status -> PENDING       -> notifies provider  (BOOKING_CREATED)
-- ==============================================================================

-- 1. Extend public.notification_type enum --------------------------------------
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_CREATED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_CONFIRMED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_REJECTED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_CANCELLED';

-- 2. Trigger function ----------------------------------------------------------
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
  -- Only fire on INSERT or when booking status actually changes.
  IF TG_OP = 'UPDATE' AND NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  BEGIN
    v_booking_number := COALESCE(NULLIF(btrim(NEW.booking_number), ''), NEW.id::text);

    -- Check customer account is active/non-deleted and get display name.
    SELECT
      (u.status <> 'DELETED'),
      COALESCE(NULLIF(btrim(u.name), ''), 'Customer')
    INTO v_customer_active, v_customer_name
    FROM public.users u
    WHERE u.id = NEW.customer_id;

    -- Resolve provider user_id(s): company user if company_id is set,
    -- otherwise bodyguard user_id(s) from bodyguard_ids.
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
      CASE NEW.status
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

        WHEN 'PENDING' THEN
          v_event := 'BOOKING_CREATED';
          v_type := 'BOOKING_CREATED'::public.notification_type;
          v_title := 'Booking pending review';
          v_body := 'Booking ' || v_booking_number || ' is awaiting confirmation.';
          v_notify_provider := true;
      END CASE;
    END IF;

    v_data := jsonb_build_object(
      'event', v_event,
      'booking_id', NEW.id,
      'booking_number', v_booking_number,
      'status', NEW.status::text,
      'route', '/booking-detail/' || NEW.id::text
    );

    IF v_notify_customer AND COALESCE(v_customer_active, false) AND NEW.customer_id IS NOT NULL THEN
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (NEW.customer_id, v_type, v_title, v_body, v_data);
    END IF;

    IF v_notify_provider AND array_length(v_provider_user_ids, 1) IS NOT NULL THEN
      FOREACH v_recipient_id IN ARRAY v_provider_user_ids LOOP
        IF v_recipient_id IS NOT NULL THEN
          INSERT INTO public.notifications (user_id, type, title, body, data)
          VALUES (v_recipient_id, v_type, v_title, v_body, v_data);
        END IF;
      END LOOP;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Booking notification failed for booking %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

-- 3. Trigger on public.bookings ------------------------------------------------
DROP TRIGGER IF EXISTS trg_bookings_notifications ON public.bookings;
CREATE TRIGGER trg_bookings_notifications
AFTER INSERT OR UPDATE OF status ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.handle_booking_notifications();

NOTIFY pgrst, 'reload schema';
