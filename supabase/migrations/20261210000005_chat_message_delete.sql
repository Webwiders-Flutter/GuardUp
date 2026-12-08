-- ==============================================================================
-- MIGRATION: Delete own chat messages
--
-- A sender can permanently delete their own message while the chat is open. A
-- read-only chat keeps its history. See documentation/chat.md.
-- ==============================================================================

GRANT DELETE ON public.messages TO authenticated;

DROP POLICY IF EXISTS "Senders can delete their messages while the chat is open" ON public.messages;
CREATE POLICY "Senders can delete their messages while the chat is open"
  ON public.messages
  FOR DELETE
  TO authenticated
  USING (
    sender_id = (select auth.uid())
    AND public.can_send_message(conversation_id)
  );

-- The image of a deleted message. Only once no message points at it.
DROP POLICY IF EXISTS "Chat senders can delete their unused images" ON storage.objects;
CREATE POLICY "Chat senders can delete their unused images"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'chat'
    AND owner_id = (select auth.uid())::text
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id::text = (storage.foldername(objects.name))[1]
        AND public.can_send_message(c.id)
        AND NOT EXISTS (
          SELECT 1
          FROM public.messages m
          WHERE m.conversation_id = c.id AND m.attachment_url = objects.name
        )
    )
  );

-- Last message and unread counts must not keep describing a deleted message.
CREATE OR REPLACE FUNCTION public.handle_message_deleted()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Lock first, so the recount below sees messages saved in the meantime.
  PERFORM 1 FROM public.conversations WHERE id = OLD.conversation_id FOR UPDATE;
  -- The whole conversation is being deleted.
  IF NOT FOUND THEN
    RETURN OLD;
  END IF;

  UPDATE public.conversations c
  SET
    (last_message, last_message_type, last_message_sender_id, last_message_at) = (
      SELECT m.message, m.message_type, m.sender_id, m.created_at
      FROM public.messages m
      WHERE m.conversation_id = c.id
      ORDER BY m.created_at DESC
      LIMIT 1
    ),
    customer_unread_count = (
      SELECT COUNT(*)
      FROM public.messages m
      WHERE m.conversation_id = c.id
        AND m.sender_id <> c.customer_id
        AND (c.customer_last_read_at IS NULL OR m.created_at > c.customer_last_read_at)
    ),
    provider_unread_count = (
      SELECT COUNT(*)
      FROM public.messages m
      WHERE m.conversation_id = c.id
        AND m.sender_id <> c.provider_id
        AND (c.provider_last_read_at IS NULL OR m.created_at > c.provider_last_read_at)
    )
  WHERE c.id = OLD.conversation_id;

  RETURN OLD;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_message_deleted()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_messages_deleted ON public.messages;
CREATE TRIGGER trg_messages_deleted
AFTER DELETE ON public.messages
FOR EACH ROW
EXECUTE FUNCTION public.handle_message_deleted();

NOTIFY pgrst, 'reload schema';
