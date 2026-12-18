-- ==============================================================================
-- Admin settings: each tab follows the permission of the area it belongs to.
--
-- The admin panel shows the booking settings read-only to an admin who can only
-- view bookings, the fee settings read-only without Transactions edit, and so
-- on. The "Admins can update admin settings" policy only checks SETTINGS UPDATE,
-- so this trigger enforces the per-tab rule in the database as well.
--
--   Tab (columns)                                              Also needs UPDATE on
--   fees + withdrawals (fees, commission, tax, hourly rates,
--     ad fee/duration, withdraw limits)                        TRANSACTIONS
--   bookings (hours, shift, reminder, booking window)          BOOKINGS
--   documents (expiry reminders)                               DOCUMENT_TYPES
--   support (email, phone, WhatsApp, hours)                    SUPPORT
--   maintenance, mobile apps                                   SETTINGS only
--
-- Columns are compared through to_jsonb(), so a column that does not exist yet
-- (or was renamed) never breaks the update. Super admin and server-side callers
-- (service role, triggers) are not affected.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.guard_admin_settings_sections()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_old jsonb := to_jsonb(OLD);
  v_new jsonb := to_jsonb(NEW);
  v_group record;
  v_column text;
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR public.is_admin() THEN
    RETURN NEW;
  END IF;

  FOR v_group IN
    SELECT * FROM (VALUES
      ('TRANSACTIONS'::public.permission_resource, ARRAY[
        'bodyguard_fee', 'company_fee', 'admin_commission_percentage',
        'tax_percentage', 'minimum_hourly_rate', 'maximum_hourly_rate',
        'ad_fee', 'ad_duration_days', 'min_withdraw_amount',
        'max_withdraw_amount', 'max_pending_withdraw_requests'
      ]),
      ('BOOKINGS', ARRAY[
        'minimum_booking_hours', 'default_start_hour', 'default_end_hour',
        'booking_expiry_reminder_hours', 'max_booking_days'
      ]),
      ('DOCUMENT_TYPES', ARRAY['remind_expiry_before', 'extended_buffer_days']),
      ('SUPPORT', ARRAY[
        'support_email', 'support_call_phone_number',
        'support_whatsapp_phone_number', 'support_hours'
      ])
    ) AS g(resource, columns)
  LOOP
    FOREACH v_column IN ARRAY v_group.columns LOOP
      IF v_new -> v_column IS DISTINCT FROM v_old -> v_column
         AND NOT public.has_permission(v_group.resource, 'UPDATE') THEN
        RAISE EXCEPTION 'You do not have permission to change this setting (% needs %: edit)',
          v_column, v_group.resource
          USING ERRCODE = '42501';
      END IF;
    END LOOP;
  END LOOP;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS guard_admin_settings_sections ON public.admin_settings;
CREATE TRIGGER guard_admin_settings_sections
BEFORE UPDATE ON public.admin_settings
FOR EACH ROW
EXECUTE FUNCTION public.guard_admin_settings_sections();

REVOKE EXECUTE ON FUNCTION public.guard_admin_settings_sections() FROM PUBLIC, anon, authenticated;
