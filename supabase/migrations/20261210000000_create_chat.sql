-- ==============================================================================
-- MIGRATION: Chat (public.conversations, public.messages)
--
-- Full write-up: documentation/chat.md
--
-- A conversation is a 1-to-1 chat between a customer and a provider (company or
-- solo guard) about one reference (reference_type + reference_id). The only
-- reference type for now is BOOKING.
--
-- The app creates conversations and messages itself; the policies below check
-- every insert. Nothing can be updated or deleted from the apps. Admins cannot
-- read chats; they can only lock or reopen a booking's chat through
-- bookings.chat_read_only.
-- ==============================================================================

-- 1. Enums ---------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.conversation_reference_type AS ENUM ('BOOKING');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE public.message_type AS ENUM ('TEXT', 'IMAGE');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- 2. Admin override on bookings ------------------------------------------------
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS chat_read_only BOOLEAN NULL;

COMMENT ON COLUMN public.bookings.chat_read_only IS
  'Admin override for the booking chat. NULL: automatic (open while CONFIRMED and not completed). TRUE: read-only. FALSE: open whatever the booking status is.';

-- Booking parties may update their bookings, so this column needs its own guard.
CREATE OR REPLACE FUNCTION public.enforce_booking_chat_read_only()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL
     AND NOT public.is_admin()
     AND (
       (TG_OP = 'INSERT' AND NEW.chat_read_only IS NOT NULL)
       OR (TG_OP = 'UPDATE' AND NEW.chat_read_only IS DISTINCT FROM OLD.chat_read_only)
     )
  THEN
    RAISE EXCEPTION 'Only admins can change chat_read_only' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_chat_read_only ON public.bookings;
CREATE TRIGGER trg_bookings_chat_read_only
BEFORE INSERT OR UPDATE ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.enforce_booking_chat_read_only();

-- 3. Tables --------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- What the chat is about. No foreign key: the target depends on the type.
  reference_type public.conversation_reference_type NOT NULL,
  reference_id UUID NOT NULL,

  -- Parties
  customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  provider_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,

  -- Last message (kept by trg_messages_inserted)
  last_message TEXT NULL,
  last_message_type public.message_type NULL,
  last_message_sender_id UUID NULL REFERENCES public.users(id) ON DELETE SET NULL,
  last_message_at TIMESTAMPTZ NULL,

  -- Read state per side
  customer_unread_count INTEGER NOT NULL DEFAULT 0,
  provider_unread_count INTEGER NOT NULL DEFAULT 0,
  customer_last_read_at TIMESTAMPTZ NULL,
  provider_last_read_at TIMESTAMPTZ NULL,

  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT conversations_reference_unique UNIQUE (reference_type, reference_id),
  CONSTRAINT conversations_distinct_parties CHECK (customer_id <> provider_id)
);

CREATE TABLE IF NOT EXISTS public.messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  message_type public.message_type NOT NULL DEFAULT 'TEXT',
  message TEXT NULL,
  attachment_url TEXT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT messages_message_length CHECK (char_length(message) <= 4000),
  CONSTRAINT messages_content_matches_type CHECK (
    (message_type = 'TEXT' AND NULLIF(btrim(message), '') IS NOT NULL AND attachment_url IS NULL)
    OR (message_type = 'IMAGE' AND NULLIF(btrim(attachment_url), '') IS NOT NULL)
  )
);

COMMENT ON TABLE public.conversations IS
  'One-to-one chat between a customer and a provider about one reference (reference_type + reference_id).';
COMMENT ON TABLE public.messages IS 'Messages of a conversation.';
COMMENT ON COLUMN public.messages.message IS 'Text of a TEXT message, or the optional caption of an IMAGE.';
COMMENT ON COLUMN public.messages.attachment_url IS 'File of an IMAGE message.';

-- 4. Indexes -------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_conversations_customer
  ON public.conversations (customer_id, last_message_at DESC);
CREATE INDEX IF NOT EXISTS idx_conversations_provider
  ON public.conversations (provider_id, last_message_at DESC);
CREATE INDEX IF NOT EXISTS idx_conversations_last_message_sender
  ON public.conversations (last_message_sender_id);
CREATE INDEX IF NOT EXISTS idx_messages_conversation
  ON public.messages (conversation_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_sender
  ON public.messages (sender_id);

-- 5. Access helpers ------------------------------------------------------------
-- Internal: whether the reference currently accepts messages. A new reference
-- type adds its own branch here and in can_start_conversation().
CREATE OR REPLACE FUNCTION public.is_chat_open(
  p_reference_type public.conversation_reference_type,
  p_reference_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE p_reference_type
    WHEN 'BOOKING' THEN COALESCE((
      SELECT COALESCE(
        NOT b.chat_read_only,
        b.status = 'CONFIRMED' AND NOT public.is_completed(b)
      )
      FROM public.bookings b
      WHERE b.id = p_reference_id
    ), false)
    ELSE false
  END;
$$;

-- Internal: neither account is blocked or deleted.
CREATE OR REPLACE FUNCTION public.can_accounts_chat(p_first uuid, p_second uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*) = 2
  FROM public.users u
  WHERE u.id IN (p_first, p_second)
    AND u.status NOT IN ('BLOCKED', 'DELETED');
$$;

-- Insert check for public.conversations.
CREATE OR REPLACE FUNCTION public.can_start_conversation(
  p_reference_type public.conversation_reference_type,
  p_reference_id uuid,
  p_customer_id uuid,
  p_provider_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    COALESCE(auth.uid() IN (p_customer_id, p_provider_id), false)
    AND public.is_chat_open(p_reference_type, p_reference_id)
    AND public.can_accounts_chat(p_customer_id, p_provider_id)
    -- The two ids must be the real parties of the reference.
    AND p_reference_type = 'BOOKING'
    AND EXISTS (
      SELECT 1
      FROM public.bookings b
      WHERE b.id = p_reference_id
        AND b.customer_id = p_customer_id
        AND CASE
          WHEN b.company_id IS NOT NULL THEN EXISTS (
            SELECT 1 FROM public.companies c
            WHERE c.id = b.company_id AND c.user_id = p_provider_id
          )
          ELSE EXISTS (
            SELECT 1 FROM public.bodyguards g
            WHERE g.id = ANY(b.bodyguard_ids) AND g.user_id = p_provider_id
          )
        END
    );
$$;

-- Insert check for public.messages.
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
  );
$$;

-- 6. Computed fields -----------------------------------------------------------
-- The booking behind a conversation. SECURITY INVOKER: bookings RLS applies.
CREATE OR REPLACE FUNCTION public.booking(public.conversations)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
ROWS 1
SET search_path = public
AS $$
  SELECT b.*
  FROM public.bookings b
  WHERE $1.reference_type = 'BOOKING' AND b.id = $1.reference_id;
$$;

-- Name and photo of the other party (users is not readable by them). The stored
-- row is read again by id, so a hand-made argument reveals nothing.
CREATE OR REPLACE FUNCTION public.peer_name(public.conversations)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(NULLIF(btrim(co.company_name), ''), u.name)
  FROM public.conversations c
  JOIN public.users u
    ON u.id = CASE WHEN c.customer_id = auth.uid() THEN c.provider_id ELSE c.customer_id END
  LEFT JOIN public.companies co ON co.user_id = u.id
  WHERE c.id = $1.id
    AND auth.uid() IN (c.customer_id, c.provider_id);
$$;

CREATE OR REPLACE FUNCTION public.peer_image_url(public.conversations)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT u.profile_image_url
  FROM public.conversations c
  JOIN public.users u
    ON u.id = CASE WHEN c.customer_id = auth.uid() THEN c.provider_id ELSE c.customer_id END
  WHERE c.id = $1.id
    AND auth.uid() IN (c.customer_id, c.provider_id);
$$;

-- Whether the caller can no longer send messages here.
CREATE OR REPLACE FUNCTION public.is_read_only(public.conversations)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT public.can_send_message($1.id);
$$;

-- 7. RPC: mark a conversation read for the caller's side only ------------------
CREATE OR REPLACE FUNCTION public.mark_conversation_read(p_conversation_id uuid)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  UPDATE public.conversations c
  SET
    customer_unread_count = CASE WHEN c.customer_id = auth.uid() THEN 0 ELSE c.customer_unread_count END,
    customer_last_read_at = CASE WHEN c.customer_id = auth.uid() THEN NOW() ELSE c.customer_last_read_at END,
    provider_unread_count = CASE WHEN c.provider_id = auth.uid() THEN 0 ELSE c.provider_unread_count END,
    provider_last_read_at = CASE WHEN c.provider_id = auth.uid() THEN NOW() ELSE c.provider_last_read_at END
  WHERE c.id = p_conversation_id
    AND auth.uid() IN (c.customer_id, c.provider_id);
$$;

-- 8. Triggers ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_message_inserted()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.conversations c
  SET
    last_message = NEW.message,
    last_message_type = NEW.message_type,
    last_message_sender_id = NEW.sender_id,
    last_message_at = NEW.created_at,
    customer_unread_count = c.customer_unread_count + (c.customer_id <> NEW.sender_id)::int,
    provider_unread_count = c.provider_unread_count + (c.provider_id <> NEW.sender_id)::int
  WHERE c.id = NEW.conversation_id;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_messages_inserted ON public.messages;
CREATE TRIGGER trg_messages_inserted
AFTER INSERT ON public.messages
FOR EACH ROW
EXECUTE FUNCTION public.handle_message_inserted();

-- reference_id has no foreign key, so clean up when a booking is deleted.
CREATE OR REPLACE FUNCTION public.delete_booking_conversations()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.conversations
  WHERE reference_type = 'BOOKING' AND reference_id = OLD.id;
  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_delete_conversations ON public.bookings;
CREATE TRIGGER trg_bookings_delete_conversations
AFTER DELETE ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.delete_booking_conversations();

DROP TRIGGER IF EXISTS set_conversations_updated_at ON public.conversations;
CREATE TRIGGER set_conversations_updated_at
BEFORE UPDATE ON public.conversations
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS set_messages_updated_at ON public.messages;
CREATE TRIGGER set_messages_updated_at
BEFORE UPDATE ON public.messages
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 9. Privileges and Row Level Security -----------------------------------------
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- Insert is limited to these columns, so counters, last message and timestamps
-- cannot be made up by a client.
REVOKE ALL ON public.conversations, public.messages FROM anon, authenticated;
GRANT SELECT ON public.conversations, public.messages TO authenticated;
GRANT INSERT (reference_type, reference_id, customer_id, provider_id)
  ON public.conversations TO authenticated;
GRANT INSERT (id, conversation_id, sender_id, message_type, message, attachment_url)
  ON public.messages TO authenticated;
GRANT ALL ON public.conversations, public.messages TO service_role;

DROP POLICY IF EXISTS "Parties can view their conversations" ON public.conversations;
CREATE POLICY "Parties can view their conversations"
  ON public.conversations
  FOR SELECT
  TO authenticated
  USING (
    customer_id = (select auth.uid())
    OR provider_id = (select auth.uid())
  );

DROP POLICY IF EXISTS "Booking parties can start a conversation" ON public.conversations;
CREATE POLICY "Booking parties can start a conversation"
  ON public.conversations
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.can_start_conversation(reference_type, reference_id, customer_id, provider_id)
  );

DROP POLICY IF EXISTS "Parties can view their messages" ON public.messages;
CREATE POLICY "Parties can view their messages"
  ON public.messages
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND (select auth.uid()) IN (c.customer_id, c.provider_id)
    )
  );

DROP POLICY IF EXISTS "Parties can send messages while the chat is open" ON public.messages;
CREATE POLICY "Parties can send messages while the chat is open"
  ON public.messages
  FOR INSERT
  TO authenticated
  WITH CHECK (
    sender_id = (select auth.uid())
    AND public.can_send_message(conversation_id)
  );

-- 10. Function access ----------------------------------------------------------
-- Internal and trigger functions are not part of the API.
REVOKE EXECUTE ON FUNCTION
  public.is_chat_open(public.conversation_reference_type, uuid),
  public.can_accounts_chat(uuid, uuid),
  public.enforce_booking_chat_read_only(),
  public.handle_message_inserted(),
  public.delete_booking_conversations()
FROM PUBLIC, anon, authenticated;

REVOKE EXECUTE ON FUNCTION
  public.can_start_conversation(public.conversation_reference_type, uuid, uuid, uuid),
  public.can_send_message(uuid),
  public.booking(public.conversations),
  public.peer_name(public.conversations),
  public.peer_image_url(public.conversations),
  public.is_read_only(public.conversations),
  public.mark_conversation_read(uuid)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
  public.can_start_conversation(public.conversation_reference_type, uuid, uuid, uuid),
  public.can_send_message(uuid),
  public.booking(public.conversations),
  public.peer_name(public.conversations),
  public.peer_image_url(public.conversations),
  public.is_read_only(public.conversations),
  public.mark_conversation_read(uuid)
TO authenticated, service_role;

-- 11. Realtime -----------------------------------------------------------------
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.conversations;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.messages;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

NOTIFY pgrst, 'reload schema';
