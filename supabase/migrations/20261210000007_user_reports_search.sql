-- ==============================================================================
-- MIGRATION: Search text for the admin's reports list
--
-- Computed field on user_reports: both parties' names, the booking number and
-- the description. SECURITY INVOKER, so it shows only what the caller can read.
-- See documentation/user_reports.md.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.report_search_text(public.user_reports)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT concat_ws(
    ' ',
    (SELECT concat_ws(' ', u.name, c.company_name)
     FROM public.users u LEFT JOIN public.companies c ON c.user_id = u.id
     WHERE u.id = $1.reporter_id),
    (SELECT concat_ws(' ', u.name, c.company_name)
     FROM public.users u LEFT JOIN public.companies c ON c.user_id = u.id
     WHERE u.id = $1.reported_user_id),
    (SELECT b.booking_number FROM public.bookings b WHERE b.id = $1.booking_id),
    $1.description
  );
$$;

REVOKE EXECUTE ON FUNCTION public.report_search_text(public.user_reports) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_search_text(public.user_reports)
  TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
