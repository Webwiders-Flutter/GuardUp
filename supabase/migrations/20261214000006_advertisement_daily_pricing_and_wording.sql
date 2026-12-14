-- =============================================================================
-- MIGRATION: Price advertisements per day, and say "advertisement"
--
-- 1. A company picks the start and end date; admin_settings.ad_fee is now the
--    price of one day.
-- 2. Notification and error texts.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

-- 1. Terms of a new advertisement ----------------------------------------------
CREATE OR REPLACE FUNCTION public.set_promotion_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_today DATE := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date;
  v_fee NUMERIC(10, 2);
  v_days INTEGER;
  v_is_admin BOOLEAN := COALESCE(public.is_admin(), false);
BEGIN
  SELECT s.ad_fee, s.ad_duration_days
    INTO STRICT v_fee, v_days
    FROM public.admin_settings s;

  NEW.start_date := COALESCE(NEW.start_date, v_today);

  IF NOT v_is_admin THEN
    IF NEW.start_date < v_today THEN
      RAISE EXCEPTION 'Advertisement start date cannot be in the past';
    END IF;
    -- Older app versions send no end date.
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
    IF NEW.end_date < NEW.start_date THEN
      RAISE EXCEPTION 'Advertisement end date cannot be before the start date';
    END IF;
    IF NEW.end_date - NEW.start_date + 1 > 90 THEN
      RAISE EXCEPTION 'An advertisement can run for at most 90 days';
    END IF;
    -- ad_fee is the price of one day.
    NEW.amount := v_fee * (NEW.end_date - NEW.start_date + 1);
    NEW.status := 'ACTIVE';
  ELSE
    NEW.amount := COALESCE(NEW.amount, v_fee);
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
  END IF;

  RETURN NEW;
END;
$$;

COMMENT ON COLUMN public.admin_settings.ad_fee IS
  'Price of one day of a company advertisement (promotion).';
COMMENT ON COLUMN public.admin_settings.ad_duration_days IS
  'Run length used only when an app version sends no end date.';

-- 2. Texts ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_promotion_notifications()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID;
  v_type public.notification_type;
  v_title TEXT;
  v_body TEXT;
BEGIN
  -- Only suspending and restoring; the company's own on/off is not an event.
  IF (OLD.status = 'BLOCKED') = (NEW.status = 'BLOCKED') THEN
    RETURN NEW;
  END IF;

  BEGIN
    SELECT c.user_id INTO v_user_id
    FROM public.companies c
    JOIN public.users u ON u.id = c.user_id
    WHERE c.id = NEW.company_id AND u.status <> 'DELETED';

    IF v_user_id IS NULL THEN
      RETURN NEW;
    END IF;

    IF NEW.status = 'BLOCKED' THEN
      v_type := 'PROMOTION_SUSPENDED';
      v_title := 'Advertisement suspended';
      v_body := 'Your advertisement "' || NEW.title || '" was suspended'
        || COALESCE(': ' || NEW.suspension_reason, '.');
    ELSE
      v_type := 'PROMOTION_RESTORED';
      v_title := 'Advertisement restored';
      v_body := 'Your advertisement "' || NEW.title || '" has been restored.';
    END IF;

    INSERT INTO public.notifications (user_id, type, title, body, data)
    VALUES (
      v_user_id,
      v_type,
      v_title,
      v_body,
      jsonb_build_object('promotion_id', NEW.id)
    );
  EXCEPTION WHEN OTHERS THEN
    -- A failed notification must not undo the suspension.
    RAISE WARNING 'Promotion notification failed for %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.enforce_single_unexpired_promotion()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Two inserts for one company wait for each other here.
  PERFORM 1 FROM public.companies WHERE id = NEW.company_id FOR NO KEY UPDATE;

  IF EXISTS (
    SELECT 1
    FROM public.promotions p
    WHERE p.company_id = NEW.company_id
      AND p.id <> NEW.id
      AND p.end_date >= (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
  ) THEN
    RAISE EXCEPTION 'You can run only one advertisement at a time. Create a new one after your current advertisement expires.'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.handle_admin_promotion_created()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID;
BEGIN
  -- An ad the company buys itself is not news to it.
  IF NOT COALESCE(public.is_admin(), false) THEN
    RETURN NEW;
  END IF;

  BEGIN
    SELECT c.user_id INTO v_user_id
    FROM public.companies c
    JOIN public.users u ON u.id = c.user_id
    WHERE c.id = NEW.company_id AND u.status <> 'DELETED';

    IF v_user_id IS NULL THEN
      RETURN NEW;
    END IF;

    INSERT INTO public.notifications (user_id, type, title, body, data)
    VALUES (
      v_user_id,
      'PROMOTION_CREATED',
      'New advertisement for your company',
      'GuardUp admin created the advertisement "' || NEW.title || '" for you. It runs from '
        || to_char(NEW.start_date, 'FMDD Mon YYYY') || ' to '
        || to_char(NEW.end_date, 'FMDD Mon YYYY') || '.',
      jsonb_build_object('promotion_id', NEW.id)
    );
  EXCEPTION WHEN OTHERS THEN
    -- A failed notification must not undo the ad.
    RAISE WARNING 'Promotion notification failed for %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

NOTIFY pgrst, 'reload schema';
