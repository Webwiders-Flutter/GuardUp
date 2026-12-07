-- Admins can approve a document while its company or bodyguard profile is
-- ACTIVE. See documentation/user_review_and_rejection.md.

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

  -- Approval is also allowed while the owner is ACTIVE; rejection is not
  -- (active owners' documents are rejected as RESUBMIT_REJECTED).
  IF NEW.status = 'REJECTED'
     OR (
       NEW.status = 'APPROVED'
       AND OLD.status NOT IN ('RESUBMITTED', 'RESUBMIT_REJECTED')
     ) THEN
    IF NEW.user_id IS NOT NULL THEN
      SELECT status INTO v_user_status FROM public.users WHERE id = NEW.user_id;
    ELSE
      SELECT status INTO v_user_status FROM public.bodyguards WHERE id = NEW.bodyguard_id;
    END IF;

    IF v_user_status NOT IN ('PENDING_APPROVAL', 'REJECTED')
       AND NOT (NEW.status = 'APPROVED' AND v_user_status = 'ACTIVE') THEN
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
