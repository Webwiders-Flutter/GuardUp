-- ==============================================================================
-- MIGRATION: User blocking (public.user_blocks)
--
-- Full write-up: documentation/user_blocks.md
--
-- One row per "A blocked B". Both can read it; only A can create or remove it.
-- While either has blocked the other, neither can send chat messages.
-- ==============================================================================

-- A surrogate key: realtime sends the primary key of deleted rows to every
-- subscriber, so it must not reveal who was involved.
CREATE TABLE IF NOT EXISTS public.user_blocks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  blocked_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT user_blocks_unique UNIQUE (blocker_id, blocked_id),
  CONSTRAINT user_blocks_not_self CHECK (blocker_id <> blocked_id)
);

COMMENT ON TABLE public.user_blocks IS 'blocker_id has blocked blocked_id.';

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked ON public.user_blocks (blocked_id);

DROP TRIGGER IF EXISTS set_user_blocks_updated_at ON public.user_blocks;
CREATE TRIGGER set_user_blocks_updated_at
BEFORE UPDATE ON public.user_blocks
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.user_blocks FROM anon, authenticated;
GRANT SELECT, DELETE ON public.user_blocks TO authenticated;
GRANT INSERT (blocker_id, blocked_id) ON public.user_blocks TO authenticated;
GRANT ALL ON public.user_blocks TO service_role;

DROP POLICY IF EXISTS "Users can view blocks that involve them" ON public.user_blocks;
CREATE POLICY "Users can view blocks that involve them"
  ON public.user_blocks
  FOR SELECT
  TO authenticated
  USING (blocker_id = (select auth.uid()) OR blocked_id = (select auth.uid()));

DROP POLICY IF EXISTS "Users can block others" ON public.user_blocks;
CREATE POLICY "Users can block others"
  ON public.user_blocks
  FOR INSERT
  TO authenticated
  WITH CHECK (blocker_id = (select auth.uid()));

DROP POLICY IF EXISTS "Users can remove their own blocks" ON public.user_blocks;
CREATE POLICY "Users can remove their own blocks"
  ON public.user_blocks
  FOR DELETE
  TO authenticated
  USING (blocker_id = (select auth.uid()));

-- Internal helper for database rules: either one has blocked the other.
CREATE OR REPLACE FUNCTION public.is_blocked_between(p_first uuid, p_second uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_blocks b
    WHERE (b.blocker_id = p_first AND b.blocked_id = p_second)
       OR (b.blocker_id = p_second AND b.blocked_id = p_first)
  );
$$;

REVOKE EXECUTE ON FUNCTION public.is_blocked_between(uuid, uuid)
  FROM PUBLIC, anon, authenticated;

-- Chat: a block makes the conversation read-only. A conversation can still be
-- opened (can_start_conversation is unchanged), so the blocker can unblock.
CREATE OR REPLACE FUNCTION public.can_send_message(p_conversation_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND auth.uid() IN (c.customer_id, c.provider_id)
      AND public.is_chat_open(c.reference_type, c.reference_id)
      AND public.can_accounts_chat(c.customer_id, c.provider_id)
      AND NOT public.is_blocked_between(c.customer_id, c.provider_id)
  );
$$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.user_blocks;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

NOTIFY pgrst, 'reload schema';
