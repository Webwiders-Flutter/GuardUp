-- ==============================================================================
-- MIGRATION: Setting to show or hide company ads in the mobile app
--
-- admin_settings.show_company_ad (default true). While false the app hides
-- everything about ads: the customer slider, the company's ad screens, and ad
-- transactions and notifications. Nothing is deleted or stopped: live ads,
-- payments and the admin panel work as before.
--
-- Full write-up: documentation/promotions.md
-- ==============================================================================

ALTER TABLE public.admin_settings
  ADD COLUMN IF NOT EXISTS show_company_ad BOOLEAN NOT NULL DEFAULT true;

COMMENT ON COLUMN public.admin_settings.show_company_ad IS
  'False hides everything about company ads in the mobile app. The admin panel is not affected.';

-- Rewrites the live definition instead of repeating it, and fails loudly if the
-- expected text is not there (same approach as 20261223000004).
CREATE FUNCTION pg_temp.replace_in_function(p_name TEXT, p_old TEXT, p_new TEXT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
  v_def TEXT := pg_get_functiondef(('public.' || p_name)::regproc);
BEGIN
  IF position(p_old IN v_def) = 0 THEN
    RAISE EXCEPTION 'Expected text not found in %: %', p_name, p_old;
  END IF;
  EXECUTE replace(v_def, p_old, p_new);
END;
$$;

-- On the Fees tab, so it needs the same permission as the ad fee.
SELECT pg_temp.replace_in_function(
  'guard_admin_settings_sections',
  '''ad_fee'', ',
  '''ad_fee'', ''show_company_ad'', '
);

-- No push about an ad to an app user while ads are hidden. The notification is
-- still saved, and admins and staff still get theirs.
SELECT pg_temp.replace_in_function(
  'handle_notification_inserted',
  '  PERFORM public.invoke_edge_function(',
  '  IF (NEW.type::text LIKE ''PROMOTION\_%'' OR NEW.data->>''reference_type'' = ''promotion'')
     AND EXISTS (SELECT 1 FROM public.admin_settings s WHERE NOT s.show_company_ad)
     AND EXISTS (
       SELECT 1 FROM public.users u
       WHERE u.id = NEW.user_id AND u.role NOT IN (''ADMIN'', ''SUBADMIN'')
     ) THEN
    RETURN NEW;
  END IF;

  PERFORM public.invoke_edge_function('
);

DROP FUNCTION pg_temp.replace_in_function(TEXT, TEXT, TEXT);

NOTIFY pgrst, 'reload schema';
