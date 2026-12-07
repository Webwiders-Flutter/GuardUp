-- =============================================================================
-- MIGRATION: Ad suspension reason and company notifications
--
-- 1. Column: promotions.suspension_reason
-- 2. Trigger: only a BLOCKED ad keeps a reason
-- 3. Trigger: tell the company when its ad is suspended or restored
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

-- 1. Column --------------------------------------------------------------------
ALTER TABLE public.promotions
  ADD COLUMN IF NOT EXISTS suspension_reason TEXT NULL;

COMMENT ON COLUMN public.promotions.suspension_reason IS
  'Why an admin suspended the ad. Null unless status is BLOCKED.';

-- 2. Reason follows the status -------------------------------------------------
CREATE OR REPLACE FUNCTION public.sync_promotion_suspension_reason()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'BLOCKED' THEN
    NEW.suspension_reason := NULLIF(btrim(NEW.suspension_reason), '');
  ELSE
    NEW.suspension_reason := NULL;
  END IF;
  RETURN NEW;
END;
$$;

-- Named to run after set_promotions_terms (triggers fire in name order).
DROP TRIGGER IF EXISTS sync_promotions_suspension_reason ON public.promotions;
CREATE TRIGGER sync_promotions_suspension_reason
BEFORE INSERT OR UPDATE ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.sync_promotion_suspension_reason();

-- 3. Notifications -------------------------------------------------------------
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
      v_title := 'Ad suspended';
      v_body := 'Your ad "' || NEW.title || '" was suspended'
        || COALESCE(': ' || NEW.suspension_reason, '.');
    ELSE
      v_type := 'PROMOTION_RESTORED';
      v_title := 'Ad restored';
      v_body := 'Your ad "' || NEW.title || '" has been restored.';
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

DROP TRIGGER IF EXISTS notify_promotions_suspension ON public.promotions;
CREATE TRIGGER notify_promotions_suspension
AFTER UPDATE OF status ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.handle_promotion_notifications();

NOTIFY pgrst, 'reload schema';
