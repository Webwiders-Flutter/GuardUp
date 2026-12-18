-- ==============================================================================
-- MIGRATION: Admin access by permission instead of "is admin"
--
-- Full write-up: documentation/admin_roles_and_permissions.md
--
-- Until now every admin-only RLS policy and RPC called public.is_admin(), which
-- is true for the super admin (role ADMIN) only. A sub-admin therefore had no
-- access at all. This migration swaps is_admin() for
-- has_permission(<resource>, <action>) in the modules a sub-admin can be given.
--
-- It rewrites the LIVE definitions instead of repeating them, so it cannot
-- drift from what earlier migrations (and later edits in the dashboard) left in
-- place. Each step fails loudly if what it expects is not there.
--
-- Not converted on purpose (super admin only): user_devices, saved, the Ask
-- GuardUp assistant functions, role / sub-admin management.
--
-- is_admin() itself is unchanged: it still means "super admin".
-- ==============================================================================

-- 1. POLICIES -------------------------------------------------------------------
-- Table -> resource. The action comes from the policy command:
--   SELECT -> READ, INSERT -> CREATE, UPDATE -> UPDATE, DELETE -> DELETE.
-- A FOR ALL policy is split into four policies, one per command.
DO $$
DECLARE
  -- table name -> permission_resource
  v_tables CONSTANT jsonb := jsonb_build_object(
    'users', 'USERS',
    'bodyguards', 'USERS',
    'companies', 'USERS',
    'user_documents', 'USERS',
    'user_bank_accounts', 'USERS',
    'bookings', 'BOOKINGS',
    'booking_slots', 'BOOKINGS',
    'transactions', 'TRANSACTIONS',
    'user_reports', 'REPORTS',
    'user_report_messages', 'REPORTS',
    'conversations', 'REPORTS',
    'messages', 'REPORTS',
    'reviews', 'REVIEWS',
    'promotions', 'PROMOTIONS',
    'services', 'SERVICES',
    'document_types', 'DOCUMENT_TYPES',
    'membership_plans', 'MEMBERSHIP_PLANS',
    'user_memberships', 'MEMBERSHIP_PLANS',
    'legal_content', 'LEGAL_CONTENT',
    'notifications', 'NOTIFICATIONS',
    'contact_us', 'SUPPORT',
    'admin_settings', 'SETTINGS'
  );
  -- storage.objects policies, by name. The "admin" bucket holds icons and images
  -- uploaded from several modules, so writing to it needs the matching action on
  -- ANY resource.
  v_storage CONSTANT jsonb := jsonb_build_object(
    'Admins can insert admin bucket files', 'has_any_permission(''CREATE'')',
    'Admins can update admin bucket files', 'has_any_permission(''UPDATE'')',
    'Admins can delete admin bucket files', 'has_any_permission(''DELETE'')',
    'Owner or admin can read documents', 'has_permission(''USERS'', ''READ'')',
    'Chat parties can read images', 'has_permission(''REPORTS'', ''READ'')'
  );
  c_is_admin CONSTANT text := '(public\.)?is_admin\(\)';
  r record;
  v_resource text;
  v_repl text;
  v_qual text;
  v_check text;
  v_cmd text;
  v_action text;
  v_converted integer := 0;
BEGIN
  FOR r IN
    SELECT schemaname, tablename, policyname, cmd, roles, qual, with_check
    FROM pg_policies
    WHERE (schemaname = 'public' OR (schemaname = 'storage' AND tablename = 'objects'))
      AND (COALESCE(qual, '') ~ c_is_admin OR COALESCE(with_check, '') ~ c_is_admin)
    ORDER BY schemaname, tablename, policyname
  LOOP
    IF r.schemaname = 'storage' THEN
      v_repl := v_storage ->> r.policyname;
      IF v_repl IS NULL THEN
        RAISE NOTICE 'Skipped storage policy "%" (stays super admin only)', r.policyname;
        CONTINUE;
      END IF;
      v_repl := 'public.' || v_repl;
    ELSE
      v_resource := v_tables ->> r.tablename;
      IF v_resource IS NULL THEN
        RAISE NOTICE 'Skipped policy "%" on % (stays super admin only)', r.policyname, r.tablename;
        CONTINUE;
      END IF;
    END IF;

    IF r.cmd = 'ALL' THEN
      -- One policy per command, each with its own action.
      FOREACH v_cmd IN ARRAY ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE'] LOOP
        v_action := CASE v_cmd
          WHEN 'SELECT' THEN 'READ' WHEN 'INSERT' THEN 'CREATE' ELSE v_cmd END;
        IF r.schemaname <> 'storage' THEN
          v_repl := format('public.has_permission(%L, %L)', v_resource, v_action);
        END IF;
        v_qual := regexp_replace(COALESCE(r.qual, r.with_check), c_is_admin, v_repl, 'g');
        v_check := regexp_replace(COALESCE(r.with_check, r.qual), c_is_admin, v_repl, 'g');

        EXECUTE format(
          'CREATE POLICY %I ON %I.%I FOR %s TO %s %s',
          left(r.policyname, 55) || ' (' || lower(v_action) || ')',
          r.schemaname, r.tablename, v_cmd,
          array_to_string(r.roles, ', '),
          CASE v_cmd
            WHEN 'SELECT' THEN format('USING (%s)', v_qual)
            WHEN 'DELETE' THEN format('USING (%s)', v_qual)
            WHEN 'INSERT' THEN format('WITH CHECK (%s)', v_check)
            ELSE format('USING (%s) WITH CHECK (%s)', v_qual, v_check)
          END
        );
      END LOOP;
      EXECUTE format('DROP POLICY %I ON %I.%I', r.policyname, r.schemaname, r.tablename);
    ELSE
      v_action := CASE r.cmd
        WHEN 'SELECT' THEN 'READ' WHEN 'INSERT' THEN 'CREATE' ELSE r.cmd END;
      IF r.schemaname <> 'storage' THEN
        v_repl := format('public.has_permission(%L, %L)', v_resource, v_action);
      END IF;
      v_qual := CASE WHEN r.qual IS NULL THEN NULL
                     ELSE regexp_replace(r.qual, c_is_admin, v_repl, 'g') END;
      v_check := CASE WHEN r.with_check IS NULL THEN NULL
                      ELSE regexp_replace(r.with_check, c_is_admin, v_repl, 'g') END;

      EXECUTE format(
        'ALTER POLICY %I ON %I.%I%s%s',
        r.policyname, r.schemaname, r.tablename,
        CASE WHEN v_qual IS NULL THEN '' ELSE format(' USING (%s)', v_qual) END,
        CASE WHEN v_check IS NULL THEN '' ELSE format(' WITH CHECK (%s)', v_check) END
      );
    END IF;

    v_converted := v_converted + 1;
  END LOOP;

  RAISE NOTICE 'Converted % policies from is_admin() to has_permission()', v_converted;
END;
$$;

-- 2. FUNCTIONS ------------------------------------------------------------------
-- Replaces text in the live definition of every overload of public.<name>.
-- Raises when no overload contains p_from, so a renamed or rewritten function
-- stops the migration instead of silently keeping the old check.
CREATE OR REPLACE FUNCTION pg_temp.patch_function(p_name text, p_from text, p_to text)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
  v_def text;
  v_patched integer := 0;
BEGIN
  FOR r IN
    SELECT p.oid FROM pg_proc p
    WHERE p.proname = p_name AND p.pronamespace = 'public'::regnamespace
  LOOP
    v_def := pg_get_functiondef(r.oid);
    IF position(p_from IN v_def) > 0 THEN
      EXECUTE replace(v_def, p_from, p_to);
      v_patched := v_patched + 1;
    END IF;
  END LOOP;

  IF v_patched = 0 THEN
    RAISE EXCEPTION 'patch_function(%): "%" not found in any definition', p_name, p_from;
  END IF;
END;
$$;

DO $$
BEGIN
  -- Users: reviewing, deleting and editing accounts and their services.
  PERFORM pg_temp.patch_function('delete_user', 'public.is_admin()', 'public.has_permission(''USERS'', ''DELETE'')');
  -- Admin and sub-admin accounts are removed through the manage-subadmin
  -- Edge Function, never through this RPC.
  PERFORM pg_temp.patch_function('delete_user', 'v_user.role = ''ADMIN''', 'v_user.role IN (''ADMIN'', ''SUBADMIN'')');
  PERFORM pg_temp.patch_function('set_user_services', 'public.is_admin()', 'public.has_permission(''USERS'', ''UPDATE'')');
  PERFORM pg_temp.patch_function('set_bodyguard_services', 'public.is_admin()', 'public.has_permission(''USERS'', ''UPDATE'')');
  PERFORM pg_temp.patch_function('listing_documents', 'public.is_admin()', 'public.has_permission(''USERS'', ''READ'')');
  PERFORM pg_temp.patch_function('guard_profile_ownership', 'public.is_admin()', 'public.has_permission(''USERS'', ''UPDATE'')');
  PERFORM pg_temp.patch_function('guard_user_document_review', 'public.is_admin()', 'public.has_permission(''USERS'', ''UPDATE'')');
  PERFORM pg_temp.patch_function('notify_company_on_bodyguard_deleted', 'public.is_admin()', 'public.has_permission(''USERS'', ''DELETE'')');

  -- Bookings.
  PERFORM pg_temp.patch_function('bodyguards_available_for_slots', 'public.is_admin()', 'public.has_permission(''BOOKINGS'', ''READ'')');
  PERFORM pg_temp.patch_function('get_conflicting_pending_bookings', 'public.is_admin()', 'public.has_permission(''BOOKINGS'', ''READ'')');
  PERFORM pg_temp.patch_function('enforce_booking_chat_read_only', 'public.is_admin()', 'public.has_permission(''BOOKINGS'', ''UPDATE'')');
  PERFORM pg_temp.patch_function('enforce_booking_timezone', 'public.is_admin()', 'public.has_permission(''BOOKINGS'', ''UPDATE'')');

  -- Transactions.
  PERFORM pg_temp.patch_function('get_admin_total_earnings', 'public.is_admin()', 'public.has_permission(''TRANSACTIONS'', ''READ'')');

  -- Reviews.
  PERFORM pg_temp.patch_function('guard_review_aggregates', 'public.is_admin()', 'public.has_permission(''REVIEWS'', ''UPDATE'')');

  -- Promotions.
  PERFORM pg_temp.patch_function('handle_admin_promotion_created', 'public.is_admin()', 'public.has_permission(''PROMOTIONS'', ''CREATE'')');
  PERFORM pg_temp.patch_function('protect_promotion_terms', 'public.is_admin()', 'public.has_permission(''PROMOTIONS'', ''UPDATE'')');
  -- set_promotion_terms runs on INSERT only: the admin may set the dates and amount.
  PERFORM pg_temp.patch_function('set_promotion_terms', 'public.is_admin()', 'public.has_permission(''PROMOTIONS'', ''CREATE'')');

  -- Notifications.
  PERFORM pg_temp.patch_function('create_and_send_notification', 'public.is_admin()', 'public.has_permission(''NOTIFICATIONS'', ''CREATE'')');
END;
$$;

-- 3. REPORT ---------------------------------------------------------------------
-- What still calls is_admin() after the conversion. These are super admin only
-- on purpose (see the header); anything else listed here was missed.
DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT 'policy' AS kind, tablename || ': ' || policyname AS name
    FROM pg_policies
    WHERE schemaname IN ('public', 'storage')
      AND (COALESCE(qual, '') ~ 'is_admin\(\)' OR COALESCE(with_check, '') ~ 'is_admin\(\)')
    UNION ALL
    SELECT 'function', p.proname
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace
      AND p.proname <> 'is_admin'
      AND CASE WHEN p.prokind = 'f' THEN pg_get_functiondef(p.oid) ELSE '' END ~ 'is_admin\(\)'
    ORDER BY 1, 2
  LOOP
    RAISE NOTICE 'Still super admin only: % %', r.kind, r.name;
  END LOOP;
END;
$$;
