-- ==============================================================================
-- MIGRATION: User reports (public.user_reports, public.user_report_messages)
--
-- Full write-up: documentation/user_reports.md
--
-- A party of a booking can report the other side. The booking's chat is copied
-- at that moment, and admins can read the chat of a reported booking.
-- ==============================================================================

-- 1. Enums ---------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.user_report_reason AS ENUM
    ('HARASSMENT', 'FRAUD', 'NO_SHOW', 'UNPROFESSIONAL', 'OTHER');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE public.user_report_status AS ENUM
    ('PENDING', 'IN_REVIEW', 'ACTION_TAKEN', 'DISMISSED');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- 2. Tables --------------------------------------------------------------------
-- A report outlives the accounts and booking it is about.
CREATE TABLE IF NOT EXISTS public.user_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id UUID NULL REFERENCES public.users(id) ON DELETE SET NULL,
  reported_user_id UUID NULL REFERENCES public.users(id) ON DELETE SET NULL,
  booking_id UUID NULL REFERENCES public.bookings(id) ON DELETE SET NULL,
  reason public.user_report_reason NOT NULL,
  description TEXT NULL,
  status public.user_report_status NOT NULL DEFAULT 'PENDING',
  admin_note TEXT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT user_reports_description_length CHECK (char_length(description) <= 1000)
);

-- The booking's chat as it was when reported: messages can be deleted later.
CREATE TABLE IF NOT EXISTS public.user_report_messages (
  report_id UUID NOT NULL REFERENCES public.user_reports(id) ON DELETE CASCADE,
  message_id UUID NOT NULL,
  sender_id UUID NOT NULL,
  message_type public.message_type NOT NULL,
  message TEXT NULL,
  attachment_url TEXT NULL,
  sent_at TIMESTAMPTZ NOT NULL,
  PRIMARY KEY (report_id, message_id)
);

COMMENT ON TABLE public.user_reports IS 'A booking party reporting the other side.';
COMMENT ON TABLE public.user_report_messages IS 'Copy of the reported booking''s chat.';

CREATE INDEX IF NOT EXISTS idx_user_reports_reporter ON public.user_reports (reporter_id);
CREATE INDEX IF NOT EXISTS idx_user_reports_reported ON public.user_reports (reported_user_id);
CREATE INDEX IF NOT EXISTS idx_user_reports_booking ON public.user_reports (booking_id);
CREATE INDEX IF NOT EXISTS idx_user_report_messages_attachment
  ON public.user_report_messages (attachment_url) WHERE attachment_url IS NOT NULL;

-- One open report per person and booking.
CREATE UNIQUE INDEX IF NOT EXISTS user_reports_one_open
  ON public.user_reports (reporter_id, booking_id, reported_user_id)
  WHERE status IN ('PENDING', 'IN_REVIEW');

-- 3. Helpers -------------------------------------------------------------------
-- Insert check: the caller and the reported account are on opposite sides of
-- the booking (customer, and the company or one of its guards).
CREATE OR REPLACE FUNCTION public.can_report_user(p_booking_id uuid, p_reported_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH providers AS (
    SELECT c.user_id
    FROM public.bookings b
    JOIN public.companies c ON c.id = b.company_id
    WHERE b.id = p_booking_id
    UNION
    SELECT g.user_id
    FROM public.bookings b
    JOIN public.bodyguards g ON g.id = ANY(b.bodyguard_ids)
    WHERE b.id = p_booking_id
  )
  SELECT EXISTS (
    SELECT 1
    FROM public.bookings b
    JOIN providers p
      ON (b.customer_id = auth.uid() AND p.user_id = p_reported_user_id)
      OR (b.customer_id = p_reported_user_id AND p.user_id = auth.uid())
    WHERE b.id = p_booking_id
  );
$$;

-- Used by the storage policy: users cannot read the copied messages themselves.
CREATE OR REPLACE FUNCTION public.is_reported_chat_file(p_path text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_report_messages m WHERE m.attachment_url = p_path
  );
$$;

-- 4. Triggers ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.copy_reported_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.user_report_messages
    (report_id, message_id, sender_id, message_type, message, attachment_url, sent_at)
  SELECT NEW.id, m.id, m.sender_id, m.message_type, m.message, m.attachment_url, m.created_at
  FROM public.conversations c
  JOIN public.messages m ON m.conversation_id = c.id
  WHERE c.reference_type = 'BOOKING' AND c.reference_id = NEW.booking_id;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_reports_copy_chat ON public.user_reports;
CREATE TRIGGER trg_user_reports_copy_chat
AFTER INSERT ON public.user_reports
FOR EACH ROW
EXECUTE FUNCTION public.copy_reported_chat();

DROP TRIGGER IF EXISTS set_user_reports_updated_at ON public.user_reports;
CREATE TRIGGER set_user_reports_updated_at
BEFORE UPDATE ON public.user_reports
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 5. Privileges and Row Level Security -----------------------------------------
-- Only admins read reports, so the reported person never learns of one and
-- admin_note stays private.
ALTER TABLE public.user_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_report_messages ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.user_reports, public.user_report_messages FROM anon, authenticated;
GRANT SELECT ON public.user_reports, public.user_report_messages TO authenticated;
GRANT INSERT (reporter_id, reported_user_id, booking_id, reason, description)
  ON public.user_reports TO authenticated;
GRANT UPDATE (status, admin_note) ON public.user_reports TO authenticated;
GRANT ALL ON public.user_reports, public.user_report_messages TO service_role;

DROP POLICY IF EXISTS "Booking parties can report the other side" ON public.user_reports;
CREATE POLICY "Booking parties can report the other side"
  ON public.user_reports
  FOR INSERT
  TO authenticated
  WITH CHECK (
    reporter_id = (select auth.uid())
    AND public.can_report_user(booking_id, reported_user_id)
  );

DROP POLICY IF EXISTS "Admins can view reports" ON public.user_reports;
CREATE POLICY "Admins can view reports"
  ON public.user_reports
  FOR SELECT
  TO authenticated
  USING ((select public.is_admin()));

DROP POLICY IF EXISTS "Admins can update reports" ON public.user_reports;
CREATE POLICY "Admins can update reports"
  ON public.user_reports
  FOR UPDATE
  TO authenticated
  USING ((select public.is_admin()))
  WITH CHECK ((select public.is_admin()));

DROP POLICY IF EXISTS "Admins can view reported messages" ON public.user_report_messages;
CREATE POLICY "Admins can view reported messages"
  ON public.user_report_messages
  FOR SELECT
  TO authenticated
  USING ((select public.is_admin()));

-- 6. Admin access to the chat of a reported booking ----------------------------
ALTER POLICY "Parties can view their conversations" ON public.conversations
  USING (
    customer_id = (select auth.uid())
    OR provider_id = (select auth.uid())
    OR (
      (select public.is_admin())
      AND reference_type = 'BOOKING'
      AND EXISTS (
        SELECT 1 FROM public.user_reports r
        WHERE r.booking_id = conversations.reference_id
      )
    )
  );

-- For an admin, the conversations policy above limits these to reported chats.
ALTER POLICY "Parties can view their messages" ON public.messages
  USING (
    EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND ((select auth.uid()) IN (c.customer_id, c.provider_id) OR (select public.is_admin()))
    )
  );

ALTER POLICY "Chat parties can read images" ON storage.objects
  USING (
    bucket_id = 'chat'
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id::text = (storage.foldername(objects.name))[1]
        AND ((select auth.uid()) IN (c.customer_id, c.provider_id) OR (select public.is_admin()))
    )
  );

-- A reported image stays, even when its message is deleted.
ALTER POLICY "Chat senders can delete their unused images" ON storage.objects
  USING (
    bucket_id = 'chat'
    AND owner_id = (select auth.uid())::text
    AND NOT public.is_reported_chat_file(objects.name)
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

-- 7. Function access -----------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.copy_reported_chat() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION
  public.can_report_user(uuid, uuid),
  public.is_reported_chat_file(text)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.can_report_user(uuid, uuid),
  public.is_reported_chat_file(text)
TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
