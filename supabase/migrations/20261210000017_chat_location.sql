-- ==============================================================================
-- MIGRATION: Share a location in chat
--
-- A LOCATION message holds one point (latitude, longitude) and, in `message`,
-- the address the sender picked. It is a single shared place, not live
-- tracking. See documentation/chat.md.
-- ==============================================================================

-- 1. Columns and content rule ---------------------------------------------------
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION NULL,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION NULL;

ALTER TABLE public.messages DROP CONSTRAINT IF EXISTS messages_coordinates_valid;
ALTER TABLE public.messages
  ADD CONSTRAINT messages_coordinates_valid CHECK (
    (latitude IS NULL AND longitude IS NULL)
    OR (latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180)
  );

COMMENT ON COLUMN public.messages.latitude IS 'Latitude of a LOCATION message.';
COMMENT ON COLUMN public.messages.longitude IS 'Longitude of a LOCATION message.';
COMMENT ON COLUMN public.messages.message IS
  'Text of a TEXT message, the optional caption of an IMAGE, or the address of a LOCATION.';

ALTER TABLE public.messages DROP CONSTRAINT IF EXISTS messages_content_matches_type;
ALTER TABLE public.messages
  ADD CONSTRAINT messages_content_matches_type CHECK (
    (message_type = 'TEXT' AND NULLIF(btrim(message), '') IS NOT NULL AND attachment_url IS NULL)
    OR (message_type = 'IMAGE' AND NULLIF(btrim(attachment_url), '') IS NOT NULL)
    OR (message_type = 'FILE'
        AND NULLIF(btrim(attachment_url), '') IS NOT NULL
        AND NULLIF(btrim(attachment_name), '') IS NOT NULL)
    OR (message_type = 'LOCATION'
        AND latitude IS NOT NULL AND longitude IS NOT NULL
        AND attachment_url IS NULL)
  );

GRANT INSERT (latitude, longitude) ON public.messages TO authenticated;

-- 2. Push text -----------------------------------------------------------------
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
        'body', CASE NEW.message_type
          WHEN 'LOCATION' THEN 'Shared a location'
          WHEN 'FILE' THEN COALESCE(left(NULLIF(btrim(NEW.message), ''), 150), 'File')
          WHEN 'IMAGE' THEN COALESCE(left(NULLIF(btrim(NEW.message), ''), 150), 'Photo')
          ELSE left(NULLIF(btrim(NEW.message), ''), 150)
        END,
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

-- 3. Reports keep the point too --------------------------------------------------
ALTER TABLE public.user_report_messages
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION NULL,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION NULL;

CREATE OR REPLACE FUNCTION public.copy_reported_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.user_report_messages
    (report_id, message_id, sender_id, message_type, message, attachment_url,
     attachment_name, latitude, longitude, sent_at)
  SELECT NEW.id, m.id, m.sender_id, m.message_type, m.message, m.attachment_url,
         m.attachment_name, m.latitude, m.longitude, m.created_at
  FROM public.conversations c
  JOIN public.messages m ON m.conversation_id = c.id
  WHERE c.reference_type = 'BOOKING' AND c.reference_id = NEW.booking_id;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.copy_reported_chat() FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';
