-- ==============================================================================
-- MIGRATION: Admin roles and permissions (sub-admins)
--
-- Full write-up: documentation/admin_roles_and_permissions.md
--
--   user_role = 'ADMIN'     super admin: every permission, manages roles and
--                           sub-admins. Unchanged; public.is_admin() still means
--                           "super admin only".
--   user_role = 'SUBADMIN'  limited admin. users.admin_role_id points at one
--                           admin role; the permissions of that role decide what
--                           the sub-admin may do.
--
-- Objects:
--   1. permission_resource / permission_action   what can be granted
--   2. admin_roles                                roles created by the super admin
--   3. permissions                                (role | admin role) x resource x action
--   4. users.admin_role_id (+ constraints)
--   5. has_permission(), has_any_permission(), is_staff()
--   6. get_my_admin_session()                     one call for the admin panel
--   7. save_admin_role(), delete_admin_role(), assign_admin_role()
--   8. guard_user_status_and_role()               sub-admins can never touch roles
--   9. lifecycle notifications skip SUBADMIN like ADMIN
--
-- Policies and RPCs that used is_admin() are converted in the next migration.
-- ==============================================================================

-- 1. ENUMS --------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.permission_resource AS ENUM (
    'DASHBOARD',
    'USERS',            -- customers, bodyguards, companies, their documents
    'BOOKINGS',
    'TRANSACTIONS',
    'REPORTS',
    'REVIEWS',
    'PROMOTIONS',
    'SERVICES',
    'DOCUMENT_TYPES',
    'MEMBERSHIP_PLANS',
    'LEGAL_CONTENT',
    'NOTIFICATIONS',
    'SUPPORT',          -- Help & Support (contact_us)
    'SETTINGS'
  );
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE public.permission_action AS ENUM ('READ', 'CREATE', 'UPDATE', 'DELETE');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

-- 2. ADMIN ROLES --------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.admin_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (btrim(name) <> ''),
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_roles_name ON public.admin_roles (LOWER(btrim(name)));

DROP TRIGGER IF EXISTS trg_admin_roles_updated_at ON public.admin_roles;
CREATE TRIGGER trg_admin_roles_updated_at
BEFORE UPDATE ON public.admin_roles
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 3. PERMISSIONS --------------------------------------------------------------
-- One row = one grant. A row targets EITHER every user with a user_role OR one
-- admin role, never both. Today only admin-role rows are written (by
-- save_admin_role); role-level rows are for features that later need a
-- capability per account type.
CREATE TABLE IF NOT EXISTS public.permissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  role public.user_role,
  admin_role_id UUID REFERENCES public.admin_roles (id) ON DELETE CASCADE,
  resource public.permission_resource NOT NULL,
  action public.permission_action NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT permissions_one_target CHECK (num_nonnulls(role, admin_role_id) = 1)
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_permissions_role_grant
  ON public.permissions (role, resource, action) WHERE role IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_permissions_admin_role_grant
  ON public.permissions (admin_role_id, resource, action) WHERE admin_role_id IS NOT NULL;

-- 4. USERS.ADMIN_ROLE_ID ------------------------------------------------------
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS admin_role_id UUID REFERENCES public.admin_roles (id) ON DELETE RESTRICT;

CREATE INDEX IF NOT EXISTS idx_users_admin_role_id
  ON public.users (admin_role_id) WHERE admin_role_id IS NOT NULL;

-- Only sub-admins carry an admin role, and a live sub-admin must have one.
-- (A deleted sub-admin keeps its row but loses the role, see manage-subadmin.)
ALTER TABLE public.users DROP CONSTRAINT IF EXISTS users_admin_role_matches_role;
ALTER TABLE public.users
  ADD CONSTRAINT users_admin_role_matches_role CHECK (
    (role = 'SUBADMIN' OR admin_role_id IS NULL)
    AND (role <> 'SUBADMIN' OR status = 'DELETED' OR admin_role_id IS NOT NULL)
  );

-- 5. PERMISSION CHECKS --------------------------------------------------------
-- has_permission: the one check RLS policies and RPCs use.
--   * service role                      always
--   * ADMIN                             always (same as is_admin())
--   * ACTIVE user with a matching grant by user_role or by admin role
-- SECURITY DEFINER so callers need no access to permissions / users.
CREATE OR REPLACE FUNCTION public.has_permission(
  p_resource public.permission_resource,
  p_action public.permission_action
)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT
    COALESCE(auth.jwt() ->> 'role' = 'service_role', false)
    OR EXISTS (
      SELECT 1
      FROM public.users u
      WHERE u.id = auth.uid()
        AND (
          u.role = 'ADMIN'
          OR (
            u.status = 'ACTIVE'
            AND EXISTS (
              SELECT 1
              FROM public.permissions p
              WHERE p.resource = p_resource
                AND p.action = p_action
                AND (
                  p.role = u.role
                  OR (u.admin_role_id IS NOT NULL AND p.admin_role_id = u.admin_role_id)
                )
            )
          )
        )
    );
$$;

-- has_any_permission: the caller may do p_action on at least one resource.
-- Used for shared upload buckets that are not tied to one module.
CREATE OR REPLACE FUNCTION public.has_any_permission(p_action public.permission_action)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT
    COALESCE(auth.jwt() ->> 'role' = 'service_role', false)
    OR EXISTS (
      SELECT 1
      FROM public.users u
      WHERE u.id = auth.uid()
        AND (
          u.role = 'ADMIN'
          OR (
            u.status = 'ACTIVE'
            AND EXISTS (
              SELECT 1
              FROM public.permissions p
              WHERE p.action = p_action
                AND (
                  p.role = u.role
                  OR (u.admin_role_id IS NOT NULL AND p.admin_role_id = u.admin_role_id)
                )
            )
          )
        )
    );
$$;

-- is_staff: an admin-panel account that may sign in (super admin, or an ACTIVE
-- sub-admin).
CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT
    COALESCE(auth.jwt() ->> 'role' = 'service_role', false)
    OR EXISTS (
      SELECT 1
      FROM public.users u
      WHERE u.id = auth.uid()
        AND (u.role = 'ADMIN' OR (u.role = 'SUBADMIN' AND u.status = 'ACTIVE'))
    );
$$;

-- 6. ROW LEVEL SECURITY -------------------------------------------------------
-- Reads: any admin-panel account (the role editor and the sign-in session need
-- them). There are NO write policies: roles and permissions change only through
-- save_admin_role() / delete_admin_role(), which check the caller.
ALTER TABLE public.admin_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff can view admin roles" ON public.admin_roles;
CREATE POLICY "Staff can view admin roles"
  ON public.admin_roles FOR SELECT
  TO authenticated
  USING ((select public.is_staff()));

DROP POLICY IF EXISTS "Staff can view permissions" ON public.permissions;
CREATE POLICY "Staff can view permissions"
  ON public.permissions FOR SELECT
  TO authenticated
  USING ((select public.is_staff()));

-- 7. SESSION ------------------------------------------------------------------
-- get_my_admin_session: everything the admin panel needs right after sign-in.
-- Fails for anyone who is not an admin-panel account, so a customer or a blocked
-- sub-admin never gets a half-loaded panel.
--
--   { "is_super_admin": bool,
--     "role": "ADMIN" | "SUBADMIN",
--     "admin_role": { "id": uuid, "name": text } | null,
--     "permissions": [ { "resource": "USERS", "action": "READ" }, ... ] }
--
-- Super admins get an empty list: the app treats is_super_admin as "can do
-- everything".
CREATE OR REPLACE FUNCTION public.get_my_admin_session()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
DECLARE
  v_user public.users;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
  END IF;

  SELECT * INTO v_user FROM public.users WHERE id = auth.uid();

  IF NOT FOUND
     OR NOT (
       v_user.role = 'ADMIN'
       OR (v_user.role = 'SUBADMIN' AND v_user.status = 'ACTIVE')
     ) THEN
    RAISE EXCEPTION 'This account cannot use the admin panel' USING ERRCODE = '42501';
  END IF;

  RETURN jsonb_build_object(
    'is_super_admin', v_user.role = 'ADMIN',
    'role', v_user.role::text,
    'admin_role', (
      SELECT jsonb_build_object('id', r.id, 'name', r.name)
      FROM public.admin_roles r
      WHERE r.id = v_user.admin_role_id
    ),
    'permissions', CASE
      WHEN v_user.role = 'ADMIN' THEN '[]'::jsonb
      ELSE COALESCE((
        SELECT jsonb_agg(DISTINCT jsonb_build_object(
          'resource', p.resource::text,
          'action', p.action::text
        ))
        FROM public.permissions p
        WHERE p.role = v_user.role
           OR (v_user.admin_role_id IS NOT NULL AND p.admin_role_id = v_user.admin_role_id)
      ), '[]'::jsonb)
    END
  );
END;
$$;

-- 8. ROLE MANAGEMENT (super admin only) ---------------------------------------
-- save_admin_role: creates (p_role_id NULL) or updates a role and REPLACES its
-- permissions in one transaction.
-- p_permissions: [ { "resource": "USERS", "action": "READ" }, ... ]
CREATE OR REPLACE FUNCTION public.save_admin_role(
  p_role_id UUID,
  p_name TEXT,
  p_description TEXT,
  p_permissions JSONB
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id UUID := p_role_id;
  v_name TEXT := btrim(COALESCE(p_name, ''));
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Only the administrator can manage roles' USING ERRCODE = '42501';
  END IF;

  IF v_name = '' THEN
    RAISE EXCEPTION 'Role name is required' USING ERRCODE = '22023';
  END IF;

  IF p_permissions IS NOT NULL AND jsonb_typeof(p_permissions) <> 'array' THEN
    RAISE EXCEPTION 'Permissions must be a list' USING ERRCODE = '22023';
  END IF;

  IF v_id IS NULL THEN
    INSERT INTO public.admin_roles (name, description)
    VALUES (v_name, NULLIF(btrim(COALESCE(p_description, '')), ''))
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.admin_roles
    SET name = v_name,
        description = NULLIF(btrim(COALESCE(p_description, '')), '')
    WHERE id = v_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Role not found' USING ERRCODE = 'P0002';
    END IF;
  END IF;

  DELETE FROM public.permissions WHERE admin_role_id = v_id;

  INSERT INTO public.permissions (admin_role_id, resource, action)
  SELECT DISTINCT v_id, x.resource, x.action
  FROM jsonb_to_recordset(COALESCE(p_permissions, '[]'::jsonb))
    AS x(resource public.permission_resource, action public.permission_action);

  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_admin_role(p_role_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_assigned INTEGER;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Only the administrator can manage roles' USING ERRCODE = '42501';
  END IF;

  SELECT COUNT(*) INTO v_assigned
  FROM public.users
  WHERE admin_role_id = p_role_id;

  IF v_assigned > 0 THEN
    RAISE EXCEPTION 'This role is assigned to % sub-admin(s). Reassign them first.', v_assigned
      USING ERRCODE = '23503';
  END IF;

  DELETE FROM public.admin_roles WHERE id = p_role_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Role not found' USING ERRCODE = 'P0002';
  END IF;
END;
$$;

-- assign_admin_role: changes the role of an existing sub-admin.
CREATE OR REPLACE FUNCTION public.assign_admin_role(
  p_user_id UUID,
  p_admin_role_id UUID
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Only the administrator can assign roles' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.admin_roles WHERE id = p_admin_role_id) THEN
    RAISE EXCEPTION 'Role not found' USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.users
  SET admin_role_id = p_admin_role_id,
      updated_at = NOW()
  WHERE id = p_user_id
    AND role = 'SUBADMIN'
    AND status <> 'DELETED';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sub-admin not found' USING ERRCODE = 'P0002';
  END IF;
END;
$$;

-- These are API functions for signed-in users only.
REVOKE ALL ON FUNCTION public.get_my_admin_session() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.save_admin_role(UUID, TEXT, TEXT, JSONB) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.delete_admin_role(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.assign_admin_role(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_admin_session() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.save_admin_role(UUID, TEXT, TEXT, JSONB) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.delete_admin_role(UUID) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.assign_admin_role(UUID, UUID) TO authenticated, service_role;
-- has_permission / has_any_permission / is_staff keep the default PUBLIC grant
-- on purpose: policies that also serve guests call them, and they return false
-- for anyone without a matching grant (same as is_admin()).

-- 9. GUARD: nobody can promote themselves, sub-admins cannot touch staff -------
-- Rules for direct client updates (role "authenticated" / "anon"):
--   * Super admin: no restriction.
--   * role and admin_role_id: nobody else can change them.
--   * Staff accounts (ADMIN / SUBADMIN) other than the caller's own: only the
--     super admin can change them.
--   * A sub-admin with USERS/UPDATE reviews OTHER users (status, rejection
--     reason, any profile field).
--   * Everyone else, including a sub-admin editing their own row, follows the
--     self-service rules that existed before (see 20261118000014).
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

-- 10. LIFECYCLE NOTIFICATIONS -------------------------------------------------
-- The trigger sends "account approved / suspended / deleted" messages to every
-- account except ADMIN. A SUBADMIN is an admin-panel account too, so it gets the
-- same exemption. Patched in place from the live definition.
DO $$
DECLARE
  v_def text;
  v_patched text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
  FROM pg_proc p
  WHERE p.proname = 'handle_user_lifecycle_events'
    AND p.pronamespace = 'public'::regnamespace;

  IF v_def IS NULL THEN
    RAISE EXCEPTION 'handle_user_lifecycle_events() not found';
  END IF;

  v_patched := replace(v_def, 'NEW.role <> ''ADMIN''', 'NEW.role NOT IN (''ADMIN'', ''SUBADMIN'')');

  IF v_patched = v_def THEN
    RAISE EXCEPTION 'handle_user_lifecycle_events(): expected "NEW.role <> ''ADMIN''" not found';
  END IF;

  EXECUTE v_patched;
END;
$$;
