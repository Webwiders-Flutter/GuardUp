-- ==============================================================================
-- MIGRATION: No new bookings between blocked accounts, and my blocked list
--
-- Full write-up: documentation/user_blocks.md
-- ==============================================================================

-- 1. A booking cannot be created while the customer and the provider (the
--    company, or one of the guards or their company) have a block between them.
CREATE OR REPLACE FUNCTION public.enforce_booking_not_blocked()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM (
      SELECT c.user_id
      FROM public.companies c
      WHERE c.id = NEW.company_id
      UNION ALL
      SELECT COALESCE(g.user_id, gc.user_id)
      FROM public.bodyguards g
      LEFT JOIN public.companies gc ON gc.id = g.company_id
      WHERE g.id = ANY(NEW.bodyguard_ids)
    ) provider
    WHERE public.is_blocked_between(NEW.customer_id, provider.user_id)
  ) THEN
    -- Raised as P0001, so the app shows this message.
    RAISE EXCEPTION 'This booking is not possible because one of you has blocked the other.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_not_blocked ON public.bookings;
CREATE TRIGGER trg_bookings_not_blocked
BEFORE INSERT ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.enforce_booking_not_blocked();

REVOKE EXECUTE ON FUNCTION public.enforce_booking_not_blocked()
  FROM PUBLIC, anon, authenticated;

-- 2. The accounts the caller has blocked, with a name and photo (users is not
--    readable by them). Blocks made against the caller are not listed.
CREATE OR REPLACE FUNCTION public.get_my_blocked_users()
RETURNS TABLE (user_id uuid, name text, image_url text, blocked_at timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    u.id,
    COALESCE(NULLIF(btrim(co.company_name), ''), u.name)::text,
    u.profile_image_url::text,
    b.created_at
  FROM public.user_blocks b
  JOIN public.users u ON u.id = b.blocked_id
  LEFT JOIN public.companies co ON co.user_id = u.id
  WHERE b.blocker_id = auth.uid()
  ORDER BY b.created_at DESC;
$$;

REVOKE EXECUTE ON FUNCTION public.get_my_blocked_users() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_blocked_users() TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
