-- =============================================================================
-- MIGRATION: Tell a company when an admin creates an ad for it
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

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
      'New ad for your company',
      'GuardUp admin created the ad "' || NEW.title || '" for you. It runs from '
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

REVOKE EXECUTE ON FUNCTION public.handle_admin_promotion_created()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS notify_promotions_admin_created ON public.promotions;
CREATE TRIGGER notify_promotions_admin_created
AFTER INSERT ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.handle_admin_promotion_created();
