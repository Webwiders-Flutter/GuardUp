-- Migration: read-only functions behind the Ask GuardUp admin assistant.
-- See documentation/ask_guardup.md.
--
-- Rules for every function here:
--   * STABLE, so Postgres rejects any write inside it.
--   * SECURITY INVOKER, so row level security still applies to the caller.
--   * Admin only.
--   * No emails, phone numbers, addresses, bank details or file URLs in results.

CREATE OR REPLACE FUNCTION public.assistant_require_admin()
RETURNS void
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  IF NOT COALESCE(public.is_admin(), false) THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;
END;
$$;

-- One row per account. A self-registered account is keyed by users.id; a
-- company-managed bodyguard (no login) is keyed by bodyguards.id.
CREATE OR REPLACE FUNCTION public.assistant_accounts()
RETURNS TABLE (
  kind text,
  id uuid,
  name text,
  status public.user_status,
  rejection_reason text,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT u.role::text,
         u.id,
         COALESCE(NULLIF(btrim(c.company_name), ''), NULLIF(btrim(u.name), ''), 'Unnamed'),
         u.status,
         u.rejection_reason,
         u.created_at
  FROM public.users u
  LEFT JOIN public.companies c ON c.user_id = u.id AND u.role = 'COMPANY'
  WHERE u.role <> 'ADMIN' AND public.is_admin()
  UNION ALL
  SELECT 'COMPANY_GUARD',
         b.id,
         COALESCE(NULLIF(btrim(b.name), ''), 'Unnamed'),
         b.status,
         b.rejection_reason,
         b.created_at
  FROM public.bodyguards b
  WHERE b.user_id IS NULL AND public.is_admin();
$$;

CREATE OR REPLACE FUNCTION public.assistant_user_counts(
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
      'counts', COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.kind, t.status), '[]'::jsonb)
    )
    FROM (
      SELECT a.kind, a.status::text AS status, count(*) AS total
      FROM public.assistant_accounts() a
      WHERE (p_from IS NULL OR a.created_at >= p_from)
        AND (p_to IS NULL OR a.created_at < p_to + 1)
      GROUP BY a.kind, a.status
    ) t
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.assistant_pending_approvals(
  p_kind text DEFAULT NULL,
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
    WITH pending AS (
      SELECT a.kind, a.id, a.name, a.created_at
      FROM public.assistant_accounts() a
      WHERE a.status = 'PENDING_APPROVAL'
        AND a.kind IN ('GUARD', 'COMPANY', 'COMPANY_GUARD')
        AND (p_kind IS NULL OR a.kind = p_kind)
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM pending),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.created_at)
        FROM (
          SELECT * FROM pending
          ORDER BY created_at
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) t
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- p_issue: EXPIRED | EXPIRING | RESUBMITTED | REJECTED
CREATE OR REPLACE FUNCTION public.assistant_document_issues(
  p_issue text,
  p_days integer DEFAULT 30,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  IF p_issue IS NULL OR p_issue NOT IN ('EXPIRED', 'EXPIRING', 'RESUBMITTED', 'REJECTED') THEN
    RAISE EXCEPTION 'Unknown document issue: %', p_issue USING ERRCODE = '22023';
  END IF;
  RETURN (
    WITH issues AS (
      SELECT a.kind, a.id, a.name,
             t.name AS document,
             d.status::text AS document_status,
             d.valid_till,
             d.uploaded_at
      FROM public.user_documents d
      JOIN public.document_types t ON t.id = d.document_type_id
      LEFT JOIN public.bodyguards b ON b.id = d.bodyguard_id
      JOIN public.assistant_accounts() a ON a.id = COALESCE(d.user_id, b.user_id, b.id)
      WHERE a.status NOT IN ('DELETED', 'INCOMPLETE')
        AND CASE p_issue
              WHEN 'EXPIRED' THEN NOT d.is_lifetime AND d.valid_till < CURRENT_DATE
              WHEN 'EXPIRING' THEN NOT d.is_lifetime AND d.valid_till BETWEEN CURRENT_DATE
                AND CURRENT_DATE + LEAST(GREATEST(COALESCE(p_days, 30), 1), 365)
              WHEN 'RESUBMITTED' THEN d.status = 'RESUBMITTED'
              ELSE d.status IN ('REJECTED', 'RESUBMIT_REJECTED')
            END
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM issues),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(i) ORDER BY i.valid_till NULLS LAST, i.uploaded_at)
        FROM (
          SELECT * FROM issues
          ORDER BY valid_till NULLS LAST, uploaded_at
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) i
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- Finds accounts by name, company name or email. Emails are matched but never
-- returned.
CREATE OR REPLACE FUNCTION public.assistant_search_accounts(
  p_query text,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_query text := lower(btrim(COALESCE(p_query, '')));
BEGIN
  PERFORM public.assistant_require_admin();
  IF length(v_query) < 2 THEN
    RAISE EXCEPTION 'Search needs at least 2 characters' USING ERRCODE = '22023';
  END IF;
  RETURN (
    WITH matches AS (
      SELECT a.kind, a.id, a.name, a.status::text AS status, a.created_at
      FROM public.assistant_accounts() a
      LEFT JOIN public.users u ON u.id = a.id
      WHERE strpos(lower(a.name), v_query) > 0
         OR strpos(lower(COALESCE(u.name, '')), v_query) > 0
         OR strpos(lower(COALESCE(u.email, '')), v_query) > 0
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.name)
        FROM (
          SELECT * FROM matches
          ORDER BY name
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- One account with its documents, missing required documents and bookings.
-- Returns NULL when the account does not exist.
CREATE OR REPLACE FUNCTION public.assistant_account_summary(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_account record;
  v_bodyguard_id uuid;
  v_company_id uuid;
BEGIN
  PERFORM public.assistant_require_admin();

  SELECT * INTO v_account FROM public.assistant_accounts() a WHERE a.id = p_id;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT b.id INTO v_bodyguard_id
  FROM public.bodyguards b WHERE b.id = p_id OR b.user_id = p_id LIMIT 1;
  SELECT c.id INTO v_company_id FROM public.companies c WHERE c.user_id = p_id;

  RETURN to_jsonb(v_account) || jsonb_build_object(
    'documents', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'document', t.name,
               'status', d.status,
               'valid_till', d.valid_till,
               'is_expired', COALESCE(NOT d.is_lifetime AND d.valid_till < CURRENT_DATE, false)
             ) ORDER BY t.display_order)
      FROM public.user_documents d
      JOIN public.document_types t ON t.id = d.document_type_id
      WHERE d.user_id = p_id OR d.bodyguard_id = v_bodyguard_id
    ), '[]'::jsonb),
    'missing_documents', COALESCE((
      SELECT jsonb_agg(t.name ORDER BY t.display_order)
      FROM public.document_types t
      WHERE t.is_required AND t.is_active
        AND t.target_role::text =
            CASE v_account.kind WHEN 'COMPANY_GUARD' THEN 'GUARD' ELSE v_account.kind END
        AND NOT EXISTS (
          SELECT 1 FROM public.user_documents d
          WHERE d.document_type_id = t.id
            AND (d.user_id = p_id OR d.bodyguard_id = v_bodyguard_id)
        )
    ), '[]'::jsonb),
    'booking_count', (
      SELECT count(*) FROM public.bookings k
      WHERE CASE v_account.kind
              WHEN 'CUSTOMER' THEN k.customer_id = p_id
              WHEN 'COMPANY' THEN k.company_id = v_company_id
              ELSE v_bodyguard_id = ANY (k.bodyguard_ids)
            END
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.assistant_booking_stats(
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
      SELECT k.status, k.total_amount, k.platform_commission_amount
      FROM public.bookings k
      WHERE (p_from IS NULL OR k.created_at >= p_from)
        AND (p_to IS NULL OR k.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'counts', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
        FROM (SELECT status::text AS status, count(*) AS total FROM scoped GROUP BY status) t
      ), '[]'::jsonb),
      'confirmed_amount',
        (SELECT COALESCE(sum(total_amount), 0) FROM scoped WHERE status = 'CONFIRMED'),
      'confirmed_commission',
        (SELECT COALESCE(sum(platform_commission_amount), 0) FROM scoped WHERE status = 'CONFIRMED')
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.assistant_bookings(
  p_status text DEFAULT NULL,
  p_booking_number text DEFAULT NULL,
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
      SELECT k.id, k.booking_number, k.status::text AS status, k.total_amount, k.created_at,
             u.name AS customer_name, c.company_name
      FROM public.bookings k
      LEFT JOIN public.users u ON u.id = k.customer_id
      LEFT JOIN public.companies c ON c.id = k.company_id
      WHERE (p_status IS NULL OR k.status::text = p_status)
        AND (p_booking_number IS NULL
             OR strpos(lower(k.booking_number), lower(btrim(p_booking_number))) > 0)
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

-- Counts follow the ads listing: a suspended ad never counts as expired.
CREATE OR REPLACE FUNCTION public.assistant_ad_overview(p_limit integer DEFAULT 5)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH ads AS (
      SELECT p.id, p.title, p.start_date, p.end_date, c.company_name,
             CASE
               WHEN p.status <> 'BLOCKED' AND p.end_date < CURRENT_DATE THEN 'EXPIRED'
               ELSE p.status::text
             END AS state
      FROM public.promotions p
      LEFT JOIN public.companies c ON c.id = p.company_id
    )
    SELECT jsonb_build_object(
      'counts', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
        FROM (SELECT state AS status, count(*) AS total FROM ads GROUP BY state) t
      ), '[]'::jsonb),
      'ending_soon', COALESCE((
        SELECT jsonb_agg(to_jsonb(e) ORDER BY e.end_date)
        FROM (
          SELECT id, title, company_name, end_date FROM ads
          WHERE state = 'ACTIVE' AND start_date <= CURRENT_DATE AND end_date <= CURRENT_DATE + 7
          ORDER BY end_date
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) e
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- The message text is left out on purpose: it is free text written by users.
CREATE OR REPLACE FUNCTION public.assistant_support_requests(p_limit integer DEFAULT 5)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN jsonb_build_object(
    'counts', COALESCE((
      SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
      FROM (
        SELECT status::text AS status, count(*) AS total FROM public.contact_us GROUP BY status
      ) t
    ), '[]'::jsonb),
    'oldest_open', COALESCE((
      SELECT jsonb_agg(to_jsonb(o) ORDER BY o.created_at)
      FROM (
        SELECT id, full_name, role::text AS role, status::text AS status, created_at
        FROM public.contact_us
        WHERE status IN ('PENDING', 'IN_PROGRESS')
        ORDER BY created_at
        LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
      ) o
    ), '[]'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.assistant_platform_settings()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    SELECT to_jsonb(s)
    FROM (
      SELECT admin_commission_percentage, tax_percentage, bodyguard_fee, company_fee,
             minimum_booking_hours, minimum_hourly_rate, maximum_hourly_rate,
             ad_fee, ad_duration_days, remind_expiry_before, extended_buffer_days,
             is_under_maintenance
      FROM public.admin_settings
      LIMIT 1
    ) s
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.assistant_catalog()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN jsonb_build_object(
    'services', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('name', name, 'is_active', is_active)
                       ORDER BY display_order)
      FROM public.services
    ), '[]'::jsonb),
    'document_types', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'name', name, 'target_role', target_role,
               'is_required', is_required, 'is_active', is_active
             ) ORDER BY target_role, display_order)
      FROM public.document_types
    ), '[]'::jsonb),
    'membership_plans', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'name', name, 'price_per_month', price_per_month,
               'price_per_year', price_per_year, 'discount', discount,
               'discount_type', discount_type, 'is_active', is_active
             ) ORDER BY display_order)
      FROM public.membership_plans
    ), '[]'::jsonb)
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
