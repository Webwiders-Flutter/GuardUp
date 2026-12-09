-- ==============================================================================
-- MIGRATION: Live location sharing notifications
--
-- When bookings.shared_location_status changes, inserts an in-app notification
-- (which triggers the push, see 20261117000012_notification_push_trigger.sql):
--   - -> pending   notifies the provider  (BOOKING_LOCATION_REQUESTED)
--   - -> approved  notifies the customer  (BOOKING_LOCATION_APPROVED)
--   - -> rejected  notifies the customer  (BOOKING_LOCATION_REJECTED, with reason)
-- Pausing sends nothing.
--
-- Provider = the company's user when company_id is set, otherwise the guard
-- user(s) in bodyguard_ids (same as handle_booking_notifications).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.handle_booking_location_notifications()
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
  v_reason TEXT;
  v_data JSONB;
  v_recipient_id UUID;
BEGIN
  IF NEW.shared_location_status IS NOT DISTINCT FROM OLD.shared_location_status
     OR NEW.shared_location_status NOT IN ('pending', 'approved', 'rejected') THEN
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

    v_data := jsonb_build_object(
      'event', 'BOOKING_LOCATION_' || upper(NEW.shared_location_status::text),
      'booking_id', NEW.id,
      'booking_number', v_booking_number,
      'shared_location_status', NEW.shared_location_status::text,
      'route', '/booking-detail/' || NEW.id::text
    );

    IF NEW.shared_location_status = 'pending' THEN
      v_type := 'BOOKING_LOCATION_REQUESTED'::public.notification_type;
      v_title := 'Live location requested';
      v_body := v_customer_name || ' wants to track your live location for booking '
        || v_booking_number || '.';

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

      FOREACH v_recipient_id IN ARRAY COALESCE(v_provider_user_ids, '{}') LOOP
        INSERT INTO public.notifications (user_id, type, title, body, data)
        VALUES (v_recipient_id, v_type, v_title, v_body, v_data);
      END LOOP;
    ELSIF COALESCE(v_customer_active, false) AND NEW.customer_id IS NOT NULL THEN
      IF NEW.shared_location_status = 'approved' THEN
        v_type := 'BOOKING_LOCATION_APPROVED'::public.notification_type;
        v_title := 'Location request approved';
        v_body := 'You can now track the live location for booking '
          || v_booking_number || '.';
      ELSE
        v_type := 'BOOKING_LOCATION_REJECTED'::public.notification_type;
        v_title := 'Location request rejected';
        v_reason := NULLIF(btrim(COALESCE(NEW.share_location_reason, '')), '');
        v_body := CASE
          WHEN v_reason IS NOT NULL THEN
            'Your location request for booking ' || v_booking_number
              || ' was rejected: ' || v_reason
          ELSE
            'Your location request for booking ' || v_booking_number
              || ' was rejected.'
        END;
      END IF;

      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (NEW.customer_id, v_type, v_title, v_body, v_data);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Booking location notification failed for booking %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_booking_location_notifications()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_bookings_location_notifications ON public.bookings;
CREATE TRIGGER trg_bookings_location_notifications
AFTER UPDATE OF shared_location_status ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.handle_booking_location_notifications();

NOTIFY pgrst, 'reload schema';
