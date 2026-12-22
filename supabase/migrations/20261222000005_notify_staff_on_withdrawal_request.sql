-- ==============================================================================
-- MIGRATION: Tell the admins when a withdrawal request comes in
--
-- A new row in public.withdrawal_requests notifies the super admin and every
-- ACTIVE sub-admin whose role has WITHDRAWALS/READ. It is a TRANSACTION
-- notification whose data carries "route": "/withdrawals", so tapping it (or
-- its push) opens the Withdrawals page. The push is sent by the existing
-- trigger on public.notifications.
--
-- A failure here never blocks the request: it is logged as a warning.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.notify_staff_withdrawal_requested()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_name TEXT;
  v_role TEXT;
BEGIN
  BEGIN
    SELECT
      COALESCE(NULLIF(btrim(c.company_name), ''), NULLIF(btrim(u.name), ''), 'A user'),
      CASE u.role WHEN 'GUARD' THEN 'Bodyguard' WHEN 'COMPANY' THEN 'Company' ELSE 'User' END
    INTO v_name, v_role
    FROM public.users u
    LEFT JOIN public.companies c ON c.user_id = u.id
    WHERE u.id = NEW.user_id;

    INSERT INTO public.notifications (user_id, type, title, body, data)
    SELECT
      s.id,
      'TRANSACTION'::public.notification_type,
      'New withdrawal request',
      COALESCE(v_name, 'A user') || ' (' || COALESCE(v_role, 'User')
        || ') requested a withdrawal of '
        || public.format_transaction_amount(NEW.amount, NEW.currency) || '.',
      jsonb_build_object(
        'event', 'WITHDRAWAL_REQUESTED',
        'withdrawal_request_id', NEW.id,
        'request_number', NEW.request_number,
        'user_id', NEW.user_id,
        'amount', NEW.amount,
        'currency', NEW.currency,
        'route', '/withdrawals'
      )
    FROM public.users s
    WHERE s.status <> 'DELETED'
      AND (
        s.role = 'ADMIN'
        OR (
          s.role = 'SUBADMIN'
          AND s.status = 'ACTIVE'
          AND EXISTS (
            SELECT 1
            FROM public.permissions p
            WHERE p.admin_role_id = s.admin_role_id
              AND p.resource = 'WITHDRAWALS'
              AND p.action = 'READ'
          )
        )
      );
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Withdrawal request notification failed for %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_withdrawal_requests_notify_staff ON public.withdrawal_requests;
CREATE TRIGGER trg_withdrawal_requests_notify_staff
AFTER INSERT ON public.withdrawal_requests
FOR EACH ROW
EXECUTE FUNCTION public.notify_staff_withdrawal_requested();
