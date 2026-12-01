-- ==============================================================================
-- MIGRATION: Wire RESUBMITTED and RESUBMIT_REJECTED document statuses
--
-- Keeps initial/rejected onboarding document flow unchanged (PENDING / APPROVED /
-- REJECTED drive users.status / bodyguards.status), while allowing ACTIVE owners
-- to resubmit expiring/expired documents without impacting their profile status:
--   1. ACTIVE owner re-uploads a document -> status = 'RESUBMITTED'
--      (profile stays ACTIVE).
--   2. Admin rejects a RESUBMITTED (or RESUBMIT_REJECTED) document ->
--      status = 'RESUBMIT_REJECTED' with rejection_reason stored on the
--      document; profile stays ACTIVE; an in-app (+ push) notification is sent.
--   3. Admin approves a RESUBMITTED / RESUBMIT_REJECTED document ->
--      status = 'APPROVED' and rejection_reason is cleared (profile stays ACTIVE).
-- ==============================================================================

-- 1. RLS: allow owners & companies to write PENDING or RESUBMITTED ------------
DROP POLICY IF EXISTS "Users can update own documents, admin can update all" ON public.user_documents;
DROP POLICY IF EXISTS "Users can update own pending or rejected, admin can update all" ON public.user_documents;
CREATE POLICY "Users can update own documents, admin can update all"
ON public.user_documents FOR UPDATE TO authenticated
USING (
  auth.uid() = user_id
  OR public.is_admin()
)
WITH CHECK (
  (auth.uid() = user_id AND status IN ('PENDING', 'RESUBMITTED'))
  OR public.is_admin()
);

DROP POLICY IF EXISTS "Companies can update their bodyguards' documents" ON public.user_documents;
CREATE POLICY "Companies can update their bodyguards' documents"
ON public.user_documents FOR UPDATE TO authenticated
USING (public.can_manage_bodyguard(bodyguard_id))
WITH CHECK (
  public.can_manage_bodyguard(bodyguard_id)
  AND status IN ('PENDING', 'RESUBMITTED')
);

-- 2. Guard non-admin writes: ACTIVE owners resubmit as RESUBMITTED -------------
CREATE OR REPLACE FUNCTION public.guard_user_document_review()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_owner_status public.user_status;
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR COALESCE(public.is_admin(), false) THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.status := 'PENDING';
    NEW.rejection_reason := NULL;
    RETURN NEW;
  END IF;

  IF NEW.user_id IS NOT NULL THEN
    SELECT status INTO v_owner_status FROM public.users WHERE id = NEW.user_id;
  ELSIF NEW.bodyguard_id IS NOT NULL THEN
    SELECT status INTO v_owner_status FROM public.bodyguards WHERE id = NEW.bodyguard_id;
  END IF;

  IF v_owner_status = 'ACTIVE' THEN
    NEW.status := 'RESUBMITTED';
  ELSE
    NEW.status := 'PENDING';
  END IF;

  NEW.rejection_reason := OLD.rejection_reason;
  RETURN NEW;
END;
$$;

-- 3. Review rules: restore PENDING_APPROVAL/REJECTED owner guard for normal
--    APPROVED/REJECTED reviews, while allowing RESUBMITTED/RESUBMIT_REJECTED
--    reviews for ACTIVE owners; require reason on REJECTED & RESUBMIT_REJECTED;
--    clear reason on APPROVED.
CREATE OR REPLACE FUNCTION public.enforce_user_document_review()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_status public.user_status;
BEGIN
  IF NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.rejection_reason IS NOT DISTINCT FROM OLD.rejection_reason THEN
    RETURN NEW;
  END IF;

  IF NEW.status IN ('APPROVED', 'REJECTED')
     AND NOT (
       NEW.status = 'APPROVED'
       AND OLD.status IN ('RESUBMITTED', 'RESUBMIT_REJECTED')
     ) THEN
    IF NEW.user_id IS NOT NULL THEN
      SELECT status INTO v_user_status FROM public.users WHERE id = NEW.user_id;
    ELSE
      SELECT status INTO v_user_status FROM public.bodyguards WHERE id = NEW.bodyguard_id;
    END IF;

    IF v_user_status NOT IN ('PENDING_APPROVAL', 'REJECTED') THEN
      RAISE EXCEPTION 'Documents can only be reviewed while the application is pending or rejected (current status: %)', v_user_status
        USING ERRCODE = '22023';
    END IF;
  END IF;

  IF NEW.status IN ('REJECTED', 'RESUBMIT_REJECTED') THEN
    NEW.rejection_reason := NULLIF(btrim(NEW.rejection_reason), '');
    IF NEW.rejection_reason IS NULL THEN
      RAISE EXCEPTION 'A rejection reason is required' USING ERRCODE = '22023';
    END IF;
  ELSIF NEW.status = 'APPROVED' THEN
    -- Approval is the only thing that clears the reason.
    NEW.rejection_reason := NULL;
  END IF;

  RETURN NEW;
END;
$$;

-- 4. Document rejection -> profile rejection (REJECTED only) OR notification
--    only (RESUBMIT_REJECTED).
CREATE OR REPLACE FUNCTION public.reject_user_on_document_rejected()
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
  IF NEW.status = 'REJECTED' AND OLD.status IS DISTINCT FROM 'REJECTED' THEN
    IF NEW.user_id IS NOT NULL THEN
      UPDATE public.users
      SET status = 'REJECTED',
          updated_at = NOW()
      WHERE id = NEW.user_id
        AND status = 'PENDING_APPROVAL';
    ELSIF NEW.bodyguard_id IS NOT NULL THEN
      UPDATE public.bodyguards
      SET status = 'REJECTED'
      WHERE id = NEW.bodyguard_id
        AND user_id IS NULL
        AND status = 'PENDING_APPROVAL';
    END IF;
  ELSIF NEW.status = 'RESUBMIT_REJECTED'
        AND OLD.status IS DISTINCT FROM 'RESUBMIT_REJECTED' THEN
    -- Profile stays ACTIVE; send an in-app (+ push) notification only.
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
          'DOCUMENT_RESUBMIT_REJECTED'::public.notification_type,
          'Resubmitted document rejected',
          v_doc_label || ' was rejected: ' || COALESCE(NEW.rejection_reason, 'Please review and resubmit.'),
          jsonb_build_object(
            'event', 'DOCUMENT_RESUBMIT_REJECTED',
            'document_id', NEW.id,
            'document_type_id', NEW.document_type_id,
            'bodyguard_id', NEW.bodyguard_id,
            'rejection_reason', NEW.rejection_reason
          )
        );
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'Resubmit rejection notification failed for document %: %',
        NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

-- 5. Restore original REJECTED -> PENDING_APPROVAL sync (RESUBMITTED never
--    changes an ACTIVE profile back to PENDING_APPROVAL).
CREATE OR REPLACE FUNCTION public.pending_user_on_document_resubmitted()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF OLD.status = 'REJECTED' AND NEW.status IN ('PENDING', 'APPROVED') THEN
    IF NEW.user_id IS NOT NULL THEN
      UPDATE public.users u
      SET status = 'PENDING_APPROVAL',
          updated_at = NOW()
      WHERE u.id = NEW.user_id
        AND u.status = 'REJECTED'
        AND NOT EXISTS (
          SELECT 1 FROM public.user_documents d
          WHERE d.user_id = NEW.user_id
            AND d.status = 'REJECTED'
        );
    ELSIF NEW.bodyguard_id IS NOT NULL THEN
      UPDATE public.bodyguards b
      SET status = 'PENDING_APPROVAL'
      WHERE b.id = NEW.bodyguard_id
        AND b.user_id IS NULL
        AND b.status = 'REJECTED'
        AND NOT EXISTS (
          SELECT 1 FROM public.user_documents d
          WHERE d.bodyguard_id = NEW.bodyguard_id
            AND d.status = 'REJECTED'
        );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

NOTIFY pgrst, 'reload schema';
