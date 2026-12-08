-- ==============================================================================
-- MIGRATION: Push notification for new chat messages
--
-- Sent straight to the send-notification Edge Function with save_to_db = false,
-- so chat messages do not fill the notifications list. The function skips users
-- who turned push off. See documentation/chat.md.
-- ==============================================================================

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
        'body', COALESCE(left(NULLIF(btrim(NEW.message), ''), 150), 'Photo'),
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

DROP TRIGGER IF EXISTS trg_messages_push ON public.messages;
CREATE TRIGGER trg_messages_push
AFTER INSERT ON public.messages
FOR EACH ROW
EXECUTE FUNCTION public.handle_message_push();
