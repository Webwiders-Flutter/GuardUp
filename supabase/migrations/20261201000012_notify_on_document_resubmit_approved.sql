-- ==============================================================================
-- MIGRATION: Notify owner when a resubmitted document is approved
--
-- Fires when user_documents.status transitions from RESUBMITTED or
-- RESUBMIT_REJECTED to APPROVED. Inserts an in-app notification
-- (DOCUMENT_RESUBMIT_APPROVED), which triggers push delivery, for either the
-- direct owner (guard/company) or the managing company (company-managed
-- bodyguard).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.notify_user_on_document_resubmit_approved()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_recipient_id UUID;
  v_doc_label TEXT;
  v_bodyguard_name TEXT;
BEGIN
  IF OLD.status IN ('RESUBMITTED', 'RESUBMIT_REJECTED')
     AND NEW.status = 'APPROVED' THEN
    BEGIN
      SELECT COALESCE(NULLIF(btrim(dt.name), ''), NULLIF(btrim(NEW.file_name), ''), 'Document')
      INTO v_doc_label
      FROM public.document_types dt
      WHERE dt.id = NEW.document_type_id;

      v_doc_label := COALESCE(v_doc_label, NULLIF(btrim(NEW.file_name), ''), 'Document');

      IF NEW.user_id IS NOT NULL THEN
        SELECT u.id INTO v_recipient_id
        FROM public.users u
        WHERE u.id = NEW.user_id
          AND u.status NOT IN ('BLOCKED', 'DELETED');
      ELSIF NEW.bodyguard_id IS NOT NULL THEN
        SELECT c.user_id, b.name
        INTO v_recipient_id, v_bodyguard_name
        FROM public.bodyguards b
        JOIN public.companies c ON c.id = b.company_id
        JOIN public.users cu ON cu.id = c.user_id
        WHERE b.id = NEW.bodyguard_id
          AND b.user_id IS NULL
          AND cu.status NOT IN ('BLOCKED', 'DELETED');

        IF NULLIF(btrim(v_bodyguard_name), '') IS NOT NULL THEN
          v_doc_label := v_doc_label || ' for ' || btrim(v_bodyguard_name);
        END IF;
      END IF;

      IF v_recipient_id IS NOT NULL THEN
        INSERT INTO public.notifications (user_id, type, title, body, data)
        VALUES (
          v_recipient_id,
          'DOCUMENT_RESUBMIT_APPROVED'::public.notification_type,
          'Resubmitted document approved',
          v_doc_label || ' has been verified and approved.',
          jsonb_build_object(
            'event', 'DOCUMENT_RESUBMIT_APPROVED',
            'document_id', NEW.id,
            'document_type_id', NEW.document_type_id,
            'bodyguard_id', NEW.bodyguard_id
          )
        );
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'Resubmit approval notification failed for document %: %',
        NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_documents_resubmit_approved ON public.user_documents;
CREATE TRIGGER trg_user_documents_resubmit_approved
AFTER UPDATE OF status ON public.user_documents
FOR EACH ROW
EXECUTE FUNCTION public.notify_user_on_document_resubmit_approved();

NOTIFY pgrst, 'reload schema';
