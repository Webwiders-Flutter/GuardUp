-- Migration: Ask GuardUp can answer about user reports, booking trends, revenue
-- and service coverage. Same rules as
-- 20261208000000_ask_guardup_read_functions.sql: STABLE, SECURITY INVOKER,
-- admin only. See documentation/ask_guardup.md.

-- Report counts by status and reason, and the most reported accounts.
CREATE OR REPLACE FUNCTION public.assistant_report_stats(
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH scoped AS (
      SELECT r.status::text AS status, r.reason::text AS reason, r.reported_user_id
      FROM public.user_reports r
      WHERE (p_from IS NULL OR r.created_at >= p_from)
        AND (p_to IS NULL OR r.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'counts', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
        FROM (SELECT status, count(*) AS total FROM scoped GROUP BY status) t
      ), '[]'::jsonb),
      'reasons', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.total DESC, t.reason)
        FROM (SELECT reason, count(*) AS total FROM scoped GROUP BY reason) t
      ), '[]'::jsonb),
      'most_reported', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.total DESC, m.name)
        FROM (
          SELECT a.kind, a.id, a.name, a.status::text AS status, count(*) AS total,
                 count(*) FILTER (WHERE s.status IN ('PENDING', 'IN_REVIEW')) AS open
          FROM scoped s
          JOIN public.assistant_accounts() a ON a.id = s.reported_user_id
          GROUP BY a.kind, a.id, a.name, a.status
          ORDER BY count(*) DESC, a.name
          LIMIT 5
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- Reports, newest first. p_status also takes OPEN (pending and in review).
-- p_side narrows p_account_id: REPORTED (against it) or REPORTER (filed by it).
-- The description and the chat are left out.
CREATE OR REPLACE FUNCTION public.assistant_reports(
  p_status text DEFAULT NULL,
  p_reason text DEFAULT NULL,
  p_account_id uuid DEFAULT NULL,
  p_side text DEFAULT NULL,
  p_booking_number text DEFAULT NULL,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT r.id, r.status::text AS status, r.reason::text AS reason, r.created_at,
             k.booking_number,
             reporter.name AS reporter_name,
             reported.name AS reported_name
      FROM public.user_reports r
      LEFT JOIN public.bookings k ON k.id = r.booking_id
      LEFT JOIN public.assistant_accounts() reporter ON reporter.id = r.reporter_id
      LEFT JOIN public.assistant_accounts() reported ON reported.id = r.reported_user_id
      WHERE (p_status IS NULL
             OR r.status::text = p_status
             OR (p_status = 'OPEN' AND r.status IN ('PENDING', 'IN_REVIEW')))
        AND (p_reason IS NULL OR r.reason::text = p_reason)
        AND (p_account_id IS NULL
             OR (p_side IS DISTINCT FROM 'REPORTER' AND r.reported_user_id = p_account_id)
             OR (p_side IS DISTINCT FROM 'REPORTED' AND r.reporter_id = p_account_id))
        AND (p_booking_number IS NULL
             OR strpos(lower(k.booking_number), lower(btrim(p_booking_number))) > 0)
        AND (p_from IS NULL OR r.created_at >= p_from)
        AND (p_to IS NULL OR r.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC)
        FROM (
          SELECT * FROM matches
          ORDER BY created_at DESC
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- One report. The Edge Function shows `description` to the admin but does not
-- send it to the model. Returns NULL when there is no such report.
CREATE OR REPLACE FUNCTION public.assistant_report_details(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    SELECT jsonb_build_object(
      'id', r.id,
      'status', r.status,
      'reason', r.reason,
      'description', r.description,
      'admin_note', r.admin_note,
      'created_at', r.created_at,
      'updated_at', r.updated_at,
      'reporter', (
        SELECT jsonb_build_object('id', a.id, 'kind', a.kind, 'name', a.name)
        FROM public.assistant_accounts() a WHERE a.id = r.reporter_id
      ),
      'reported', (
        SELECT jsonb_build_object('id', a.id, 'kind', a.kind, 'name', a.name,
                                  'status', a.status)
        FROM public.assistant_accounts() a WHERE a.id = r.reported_user_id
      ),
      'booking_number', k.booking_number,
      'booking_status', k.status,
      'copied_messages', (
        SELECT count(*) FROM public.user_report_messages m WHERE m.report_id = r.id
      ),
      'other_reports_against', (
        SELECT count(*) FROM public.user_reports o
        WHERE o.reported_user_id = r.reported_user_id AND o.id <> r.id
      )
    )
    FROM public.user_reports r
    LEFT JOIN public.bookings k ON k.id = r.booking_id
    WHERE r.id = p_id
  );
END;
$$;

-- Bookings made per day, week or month. Periods without bookings are left out.
-- Without p_from it covers the last 6 months. At most 31 latest periods.
CREATE OR REPLACE FUNCTION public.assistant_booking_trend(
  p_group text DEFAULT 'MONTH',
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_group text := lower(COALESCE(p_group, 'MONTH'));
  v_from date := COALESCE(p_from, (date_trunc('month', CURRENT_DATE) - interval '5 months')::date);
BEGIN
  PERFORM public.assistant_require_admin();
  IF v_group NOT IN ('day', 'week', 'month') THEN
    RAISE EXCEPTION 'Unknown grouping: %', p_group USING ERRCODE = '22023';
  END IF;
  RETURN jsonb_build_object(
    'from', v_from,
    'items', COALESCE((
      SELECT jsonb_agg(to_jsonb(t) ORDER BY t.period)
      FROM (
        SELECT date_trunc(v_group, k.created_at)::date AS period,
               count(*) AS bookings,
               count(*) FILTER (WHERE k.status = 'CONFIRMED') AS confirmed,
               COALESCE(sum(k.total_amount) FILTER (WHERE k.status = 'CONFIRMED'), 0)
                 AS confirmed_amount,
               COALESCE(sum(k.platform_commission_amount)
                          FILTER (WHERE k.status = 'CONFIRMED'), 0) AS commission
        FROM public.bookings k
        WHERE k.created_at >= v_from
          AND (p_to IS NULL OR k.created_at < p_to + 1)
        GROUP BY 1
        ORDER BY 1 DESC
        LIMIT 31
      ) t
    ), '[]'::jsonb)
  );
END;
$$;

-- Money from confirmed bookings and ads, by the day each was made.
CREATE OR REPLACE FUNCTION public.assistant_revenue(
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    SELECT jsonb_build_object(
             'confirmed_bookings', count(*),
             'booking_value', COALESCE(sum(k.total_amount), 0),
             'commission', COALESCE(sum(k.platform_commission_amount), 0),
             'tax', COALESCE(sum(k.tax_amount), 0),
             'discount', COALESCE(sum(k.discount_amount), 0)
           )
    FROM public.bookings k
    WHERE k.status = 'CONFIRMED'
      AND (p_from IS NULL OR k.created_at >= p_from)
      AND (p_to IS NULL OR k.created_at < p_to + 1)
  ) || (
    SELECT jsonb_build_object('ads', count(*), 'ad_fees', COALESCE(sum(p.amount), 0))
    FROM public.promotions p
    WHERE (p_from IS NULL OR p.created_at >= p_from)
      AND (p_to IS NULL OR p.created_at < p_to + 1)
  );
END;
$$;

-- Approved bodyguards (company ones included) and companies per service.
CREATE OR REPLACE FUNCTION public.assistant_service_coverage()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH offers AS (
      SELECT us.service_id, a.kind, a.id
      FROM public.user_services us
      LEFT JOIN public.bodyguards b ON b.id = us.bodyguard_id
      JOIN public.assistant_accounts() a ON a.id = COALESCE(us.user_id, b.user_id, b.id)
      WHERE a.status = 'ACTIVE'
    )
    SELECT jsonb_build_object(
      'items', COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.bodyguards DESC, t.name), '[]'::jsonb)
    )
    FROM (
      SELECT s.name, s.is_active,
             count(DISTINCT o.id) FILTER (WHERE o.kind IN ('GUARD', 'COMPANY_GUARD')) AS bodyguards,
             count(DISTINCT o.id) FILTER (WHERE o.kind = 'COMPANY') AS companies
      FROM public.services s
      LEFT JOIN offers o ON o.service_id = s.id
      GROUP BY s.id, s.name, s.is_active
    ) t
  );
END;
$$;

-- Adds p_from and p_to: bookings made in a period.
DROP FUNCTION IF EXISTS public.assistant_bookings(text, text, integer, uuid);

CREATE OR REPLACE FUNCTION public.assistant_bookings(
  p_status text DEFAULT NULL,
  p_booking_number text DEFAULT NULL,
  p_limit integer DEFAULT 5,
  p_account_id uuid DEFAULT NULL,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT k.id, k.booking_number, k.status::text AS status, k.total_amount, k.created_at,
             u.name AS customer_name, c.company_name
      FROM public.bookings k
      LEFT JOIN public.users u ON u.id = k.customer_id
      LEFT JOIN public.companies c ON c.id = k.company_id
      WHERE (p_status IS NULL OR k.status::text = p_status)
        AND (p_booking_number IS NULL
             OR strpos(lower(k.booking_number), lower(btrim(p_booking_number))) > 0)
        AND (p_account_id IS NULL
             OR k.customer_id = p_account_id
             OR c.user_id = p_account_id
             OR EXISTS (
               SELECT 1 FROM public.bodyguards b
               WHERE b.id = ANY (k.bodyguard_ids)
                 AND (b.id = p_account_id OR b.user_id = p_account_id)
             ))
        AND (p_from IS NULL OR k.created_at >= p_from)
        AND (p_to IS NULL OR k.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC)
        FROM (
          SELECT * FROM matches
          ORDER BY created_at DESC
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

DO $$
DECLARE
  v_function regprocedure;
BEGIN
  FOR v_function IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'assistant\_%'
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_function);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated, service_role', v_function);
  END LOOP;
END;
$$;

NOTIFY pgrst, 'reload schema';
