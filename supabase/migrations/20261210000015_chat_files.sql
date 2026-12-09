-- ==============================================================================
-- MIGRATION: Files (documents) in chat
--
-- A FILE message points at a file of the private `chat` bucket, like an IMAGE,
-- and keeps the name the sender picked in attachment_name (the stored path is
-- `<conversation_id>/<message_id>.<ext>`). See documentation/chat.md.
-- ==============================================================================

-- 1. Column and content rule ---------------------------------------------------
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS attachment_name TEXT NULL;

ALTER TABLE public.messages
  DROP CONSTRAINT IF EXISTS messages_attachment_name_length;
ALTER TABLE public.messages
  ADD CONSTRAINT messages_attachment_name_length
  CHECK (char_length(attachment_name) <= 255);

COMMENT ON COLUMN public.messages.attachment_name IS
  'Original file name of a FILE message.';
COMMENT ON COLUMN public.messages.attachment_url IS
  'File of an IMAGE or FILE message.';

ALTER TABLE public.messages DROP CONSTRAINT IF EXISTS messages_content_matches_type;
ALTER TABLE public.messages
  ADD CONSTRAINT messages_content_matches_type CHECK (
    (message_type = 'TEXT' AND NULLIF(btrim(message), '') IS NOT NULL AND attachment_url IS NULL)
    OR (message_type = 'IMAGE' AND NULLIF(btrim(attachment_url), '') IS NOT NULL)
    OR (message_type = 'FILE'
        AND NULLIF(btrim(attachment_url), '') IS NOT NULL
        AND NULLIF(btrim(attachment_name), '') IS NOT NULL)
  );

GRANT INSERT (attachment_name) ON public.messages TO authenticated;

-- 2. Bucket: documents as well as images ---------------------------------------
UPDATE storage.buckets
SET allowed_mime_types = ARRAY[
  'image/jpeg', 'image/png', 'image/webp',
  'application/pdf',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.ms-excel',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.ms-powerpoint',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'text/plain',
  'text/csv'
]
WHERE id = 'chat';

-- 3. Push text -----------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_message_push()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_recipient uuid;
  v_sender_name text;
BEGIN
  -- A push problem must never stop the message from being saved.
  BEGIN
    SELECT CASE WHEN c.customer_id = NEW.sender_id THEN c.provider_id ELSE c.customer_id END
    INTO v_recipient
    FROM public.conversations c
    WHERE c.id = NEW.conversation_id;

    SELECT COALESCE(NULLIF(btrim(co.company_name), ''), NULLIF(btrim(u.name), ''))
    INTO v_sender_name
    FROM public.users u
    LEFT JOIN public.companies co ON co.user_id = u.id
    WHERE u.id = NEW.sender_id;

    PERFORM public.invoke_edge_function(
      'send-notification',
      jsonb_build_object(
        'action', 'send_to_user_ids',
        'user_ids', jsonb_build_array(v_recipient),
        'title', COALESCE(v_sender_name, 'New message'),
        'body', COALESCE(
          left(NULLIF(btrim(NEW.message), ''), 150),
          CASE NEW.message_type WHEN 'FILE' THEN 'File' ELSE 'Photo' END
        ),
        'type', 'CHAT_MESSAGE',
        'data', jsonb_build_object('conversation_id', NEW.conversation_id),
        'save_to_db', false
      )
    );
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Chat push failed for message %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_message_push()
  FROM PUBLIC, anon, authenticated;

-- 4. Reports keep the file name too --------------------------------------------
ALTER TABLE public.user_report_messages
  ADD COLUMN IF NOT EXISTS attachment_name TEXT NULL;

CREATE OR REPLACE FUNCTION public.copy_reported_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.user_report_messages
    (report_id, message_id, sender_id, message_type, message, attachment_url,
     attachment_name, sent_at)
  SELECT NEW.id, m.id, m.sender_id, m.message_type, m.message, m.attachment_url,
         m.attachment_name, m.created_at
  FROM public.conversations c
  JOIN public.messages m ON m.conversation_id = c.id
  WHERE c.reference_type = 'BOOKING' AND c.reference_id = NEW.booking_id;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.copy_reported_chat() FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';
