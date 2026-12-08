-- ==============================================================================
-- MIGRATION: Images in chat
--
-- Private bucket `chat`, one folder per conversation:
-- `<conversation_id>/<message_id>.<ext>`. messages.attachment_url holds that
-- path; the app opens it with a signed link. See documentation/chat.md.
-- ==============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'chat',
  'chat',
  false,
  10485760, -- 10 MB
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

-- Only the two parties. No update or delete: sent images stay as they were.
DROP POLICY IF EXISTS "Chat parties can read images" ON storage.objects;
CREATE POLICY "Chat parties can read images"
  ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'chat'
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id::text = (storage.foldername(objects.name))[1]
        AND (select auth.uid()) IN (c.customer_id, c.provider_id)
    )
  );

DROP POLICY IF EXISTS "Chat parties can upload images while open" ON storage.objects;
CREATE POLICY "Chat parties can upload images while open"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'chat'
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id::text = (storage.foldername(objects.name))[1]
        AND public.can_send_message(c.id)
    )
  );

-- A message may only point at a file of its own conversation.
ALTER POLICY "Parties can send messages while the chat is open" ON public.messages
  WITH CHECK (
    sender_id = (select auth.uid())
    AND public.can_send_message(conversation_id)
    AND (
      attachment_url IS NULL
      OR starts_with(attachment_url, conversation_id::text || '/')
    )
  );
