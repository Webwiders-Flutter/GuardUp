-- ==============================================================================
-- MIGRATION: Blocking rejects the pending bookings between the two
--
-- When one account blocks another, every PENDING booking where they are on
-- opposite sides is set to REJECTED. The app lists them before the user
-- confirms. Unblocking does not restore them. See documentation/user_blocks.md.
-- ==============================================================================

-- Internal: PENDING bookings with one account as the customer and the other as
-- the provider (the company, otherwise one of the guards).
CREATE OR REPLACE FUNCTION public.pending_bookings_between(p_first uuid, p_second uuid)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT b.*
  FROM public.bookings b
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN b.customer_id = p_first THEN p_second
      WHEN b.customer_id = p_second THEN p_first
    END AS user_id
  ) provider
  WHERE b.status = 'PENDING'::public.booking_status
    AND b.customer_id IN (p_first, p_second)
    AND CASE
      WHEN b.company_id IS NOT NULL THEN EXISTS (
        SELECT 1 FROM public.companies c
        WHERE c.id = b.company_id AND c.user_id = provider.user_id
      )
      ELSE EXISTS (
        SELECT 1 FROM public.bodyguards g
        WHERE g.id = ANY(b.bodyguard_ids) AND g.user_id = provider.user_id
      )
    END
  ORDER BY b.created_at DESC;
$$;

-- RPC: what blocking p_user_id would reject, for the caller only.
CREATE OR REPLACE FUNCTION public.get_pending_bookings_with(p_user_id uuid)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT * FROM public.pending_bookings_between(auth.uid(), p_user_id);
$$;

CREATE OR REPLACE FUNCTION public.handle_user_block_bookings()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.bookings
  SET
    status = 'REJECTED'::public.booking_status,
    rejection_reason = 'Rejected automatically because one party blocked the other.'
  WHERE id IN (
    SELECT id FROM public.pending_bookings_between(NEW.blocker_id, NEW.blocked_id)
  );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_blocks_reject_bookings ON public.user_blocks;
CREATE TRIGGER trg_user_blocks_reject_bookings
AFTER INSERT ON public.user_blocks
FOR EACH ROW
EXECUTE FUNCTION public.handle_user_block_bookings();

REVOKE EXECUTE ON FUNCTION
  public.pending_bookings_between(uuid, uuid),
  public.handle_user_block_bookings()
FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_pending_bookings_with(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_pending_bookings_with(uuid)
  TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
