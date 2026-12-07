-- ==============================================================================
-- MIGRATION: Notify admins when an active/resubmit_rejected document is resubmitted
--
-- Fires AFTER UPDATE OF status ON public.user_documents when
-- NEW.status = 'RESUBMITTED' and OLD.status IS DISTINCT FROM 'RESUBMITTED'
-- (e.g. APPROVED -> RESUBMITTED or RESUBMIT_REJECTED -> RESUBMITTED).
-- Inserts an in-app (+ push) notification using the existing SYSTEM type for
-- every non-deleted ADMIN account.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.notify_admins_on_document_resubmitted()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doc_label TEXT;
  v_owner_label TEXT;
  v_role_label TEXT;
  v_data JSONB;
BEGIN
  IF NEW.status = 'RESUBMITTED'
     AND OLD.status IS DISTINCT FROM 'RESUBMITTED' THEN
    BEGIN
      SELECT COALESCE(NULLIF(btrim(dt.name), ''), NULLIF(btrim(NEW.file_name), ''), 'Document')
      INTO v_doc_label
      FROM public.document_types dt
      WHERE dt.id = NEW.document_type_id;

      v_doc_label := COALESCE(v_doc_label, NULLIF(btrim(NEW.file_name), ''), 'Document');

      IF NEW.user_id IS NOT NULL THEN
        SELECT
          CASE u.role
            WHEN 'COMPANY' THEN COALESCE(NULLIF(btrim(c.company_name), ''), NULLIF(btrim(u.name), ''), 'Company')
            ELSE COALESCE(NULLIF(btrim(u.name), ''), 'Bodyguard')
          END,
          CASE u.role
            WHEN 'COMPANY' THEN 'Company'
            WHEN 'GUARD' THEN 'Bodyguard'
            ELSE 'User'
          END
        INTO v_owner_label, v_role_label
        FROM public.users u
        LEFT JOIN public.companies c ON c.user_id = u.id
        WHERE u.id = NEW.user_id;
      ELSIF NEW.bodyguard_id IS NOT NULL THEN
        SELECT
          COALESCE(NULLIF(btrim(b.name), ''), 'Bodyguard')
            || COALESCE(' (' || NULLIF(btrim(c.company_name), '') || ')', ''),
          'Company Bodyguard'
        INTO v_owner_label, v_role_label
        FROM public.bodyguards b
        LEFT JOIN public.companies c ON c.id = b.company_id
        WHERE b.id = NEW.bodyguard_id;
      END IF;

      v_owner_label := COALESCE(v_owner_label, 'User');
      v_role_label := COALESCE(v_role_label, 'User');

      v_data := jsonb_build_object(
        'event', 'DOCUMENT_RESUBMITTED',
        'document_id', NEW.id,
        'document_type_id', NEW.document_type_id,
        'user_id', NEW.user_id,
        'bodyguard_id', NEW.bodyguard_id
      );

      INSERT INTO public.notifications (user_id, type, title, body, data)
      SELECT
        a.id,
        'SYSTEM'::public.notification_type,
        'Document resubmitted: ' || v_doc_label,
        v_owner_label || ' (' || v_role_label || ') resubmitted ' || v_doc_label || ' and is awaiting review.',
        v_data
      FROM public.users a
      WHERE a.role = 'ADMIN'
        AND a.status <> 'DELETED';
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'Admin resubmit notification failed for document %: %',
        NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_documents_resubmitted_notify_admin ON public.user_documents;
CREATE TRIGGER trg_user_documents_resubmitted_notify_admin
AFTER UPDATE OF status ON public.user_documents
FOR EACH ROW
EXECUTE FUNCTION public.notify_admins_on_document_resubmitted();

NOTIFY pgrst, 'reload schema';
