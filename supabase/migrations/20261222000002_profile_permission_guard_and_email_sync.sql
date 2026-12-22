-- ==============================================================================
-- MIGRATION: Enforce the PROFILE permission, keep users.email in step with login
--
-- Full write-up: documentation/admin_roles_and_permissions.md
--
--   1. Existing admin roles keep today's behaviour: PROFILE READ + UPDATE.
--   2. guard_user_status_and_role(): a sub-admin can change their own name,
--      email or phone only with PROFILE/UPDATE.
--   3. sync_user_email_from_auth(): when the login email changes (the admin
--      panel changes it through Supabase Auth), public.users.email follows.
-- ==============================================================================

-- 1. BACKFILL -----------------------------------------------------------------
INSERT INTO public.permissions (admin_role_id, resource, action)
SELECT r.id, 'PROFILE'::public.permission_resource, a.action
FROM public.admin_roles r
CROSS JOIN (VALUES ('READ'::public.permission_action), ('UPDATE'::public.permission_action)) AS a(action)
ON CONFLICT DO NOTHING;

-- 2. GUARD --------------------------------------------------------------------
-- Same as 20261219000001, plus the own-profile rule for sub-admins.
CREATE OR REPLACE FUNCTION public.guard_user_status_and_role()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR public.is_admin() THEN
    RETURN NEW;
  END IF;

  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'You cannot change your role'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.admin_role_id IS DISTINCT FROM OLD.admin_role_id THEN
    RAISE EXCEPTION 'You cannot change the admin role'
      USING ERRCODE = '42501';
  END IF;

  IF OLD.role IN ('ADMIN', 'SUBADMIN') AND OLD.id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Only the administrator can change an admin account'
      USING ERRCODE = '42501';
  END IF;

  IF OLD.role = 'SUBADMIN'
     AND OLD.id = auth.uid()
     AND (
       NEW.name IS DISTINCT FROM OLD.name
       OR NEW.email IS DISTINCT FROM OLD.email
       OR NEW.phone_code IS DISTINCT FROM OLD.phone_code
       OR NEW.phone_number IS DISTINCT FROM OLD.phone_number
     )
     AND NOT public.has_permission('PROFILE', 'UPDATE') THEN
    RAISE EXCEPTION 'You are not allowed to change your profile'
      USING ERRCODE = '42501';
  END IF;

  IF OLD.id IS DISTINCT FROM auth.uid()
     AND public.has_permission('USERS', 'UPDATE') THEN
    RETURN NEW;
  END IF;

  IF NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason THEN
    RAISE EXCEPTION 'You cannot change the rejection reason'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status
     AND NOT (OLD.status IN ('INCOMPLETE', 'REJECTED') AND NEW.status = 'PENDING_APPROVAL') THEN
    RAISE EXCEPTION 'You cannot change your status from % to %', OLD.status, NEW.status
      USING ERRCODE = '42501',
            HINT = 'To delete your account call the delete_user() RPC.';
  END IF;

  RETURN NEW;
END;
$$;

-- 3. EMAIL SYNC ---------------------------------------------------------------
-- SECURITY DEFINER: runs as the owner, so the guard above lets it through.
CREATE OR REPLACE FUNCTION public.sync_user_email_from_auth()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.email IS NOT NULL
     AND NEW.email IS DISTINCT FROM OLD.email THEN
    UPDATE public.users
    SET email = NEW.email
    WHERE id = NEW.id
      AND email IS DISTINCT FROM NEW.email;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_email_changed ON auth.users;
CREATE TRIGGER on_auth_user_email_changed
  AFTER UPDATE OF email ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_user_email_from_auth();
