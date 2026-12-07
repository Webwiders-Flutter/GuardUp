-- Migration: more read-only functions behind the Ask GuardUp admin assistant.
-- Same rules as 20261208000000_ask_guardup_read_functions.sql: STABLE,
-- SECURITY INVOKER, admin only, and no emails, phone numbers, addresses, bank
-- details or file URLs in results. See documentation/ask_guardup.md.

-- The published English text of one policy page, one row per audience.
CREATE OR REPLACE FUNCTION public.assistant_policy_content(
  p_page text,
  p_role text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN jsonb_build_object(
    'items', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'role', l.role,
               'content_html', l.content_html,
               'last_published_at', l.last_published_at
             ) ORDER BY l.role)
      FROM public.legal_content l
      WHERE l.content_type::text = p_page
        AND l.language::text = 'en'
        AND (p_role IS NULL OR l.role::text = p_role)
    ), '[]'::jsonb)
  );
END;
$$;

-- Accounts matching filters, newest first. p_company_id is the company's
-- account id and lists the bodyguards that company manages.
CREATE OR REPLACE FUNCTION public.assistant_list_accounts(
  p_kind text DEFAULT NULL,
  p_status text DEFAULT NULL,
  p_company_id uuid DEFAULT NULL,
  p_featured boolean DEFAULT NULL,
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
      SELECT a.kind, a.id, a.name, a.status::text AS status, a.created_at
      FROM public.assistant_accounts() a
      WHERE (p_kind IS NULL OR a.kind = p_kind)
        AND (p_status IS NULL OR a.status::text = p_status)
        -- Deleted accounts only show when asked for.
        AND (p_status IS NOT NULL OR a.status <> 'DELETED')
        AND (p_from IS NULL OR a.created_at >= p_from)
        AND (p_to IS NULL OR a.created_at < p_to + 1)
        AND (p_company_id IS NULL OR EXISTS (
          SELECT 1
          FROM public.bodyguards b
          JOIN public.companies c ON c.id = b.company_id
          WHERE c.user_id = p_company_id AND a.id = COALESCE(b.user_id, b.id)
        ))
        AND (p_featured IS NULL OR p_featured = (
          EXISTS (SELECT 1 FROM public.bodyguards b
                  WHERE (b.id = a.id OR b.user_id = a.id) AND b.is_featured)
          OR EXISTS (SELECT 1 FROM public.companies c
                     WHERE c.user_id = a.id AND c.is_featured)
        ))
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

-- Adds profile facts (rating, rate, featured, company, services) to the summary.
CREATE OR REPLACE FUNCTION public.assistant_account_summary(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_account record;
  v_guard public.bodyguards%ROWTYPE;
  v_company public.companies%ROWTYPE;
BEGIN
  PERFORM public.assistant_require_admin();

  SELECT * INTO v_account FROM public.assistant_accounts() a WHERE a.id = p_id;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT * INTO v_guard
  FROM public.bodyguards b WHERE b.id = p_id OR b.user_id = p_id LIMIT 1;
  SELECT * INTO v_company FROM public.companies c WHERE c.user_id = p_id;

  RETURN to_jsonb(v_account) || jsonb_build_object(
    'is_featured', COALESCE(v_guard.is_featured, v_company.is_featured),
    'rating', COALESCE(v_guard.rating, v_company.rating::numeric),
    'hourly_rate', v_guard.hourly_rate,
    'experience_years', COALESCE(v_guard.experience_years, v_company.experience_years),
    'is_switched_on', v_guard.is_active,
    'company_name', (
      SELECT c.company_name FROM public.companies c WHERE c.id = v_guard.company_id
    ),
    'bodyguard_count', CASE WHEN v_company.id IS NULL THEN NULL ELSE (
      SELECT count(*) FROM public.bodyguards b
      WHERE b.company_id = v_company.id AND b.status <> 'DELETED'
    ) END,
    'services', COALESCE((
      SELECT jsonb_agg(DISTINCT s.name)
      FROM public.user_services us
      JOIN public.services s ON s.id = us.service_id
      WHERE us.user_id = p_id OR us.bodyguard_id = v_guard.id
    ), '[]'::jsonb),
    'documents', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'document', t.name,
               'status', d.status,
               'valid_till', d.valid_till,
               'is_expired', COALESCE(NOT d.is_lifetime AND d.valid_till < CURRENT_DATE, false)
             ) ORDER BY t.display_order)
      FROM public.user_documents d
      JOIN public.document_types t ON t.id = d.document_type_id
      WHERE d.user_id = p_id OR d.bodyguard_id = v_guard.id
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
            AND (d.user_id = p_id OR d.bodyguard_id = v_guard.id)
        )
    ), '[]'::jsonb),
    'booking_count', (
      SELECT count(*) FROM public.bookings k
      WHERE CASE v_account.kind
              WHEN 'CUSTOMER' THEN k.customer_id = p_id
              WHEN 'COMPANY' THEN k.company_id = v_company.id
              ELSE v_guard.id = ANY (k.bodyguard_ids)
            END
    )
  );
END;
$$;

-- Adds p_account_id: bookings of one customer, bodyguard or company account.
DROP FUNCTION IF EXISTS public.assistant_bookings(text, text, integer);

CREATE OR REPLACE FUNCTION public.assistant_bookings(
  p_status text DEFAULT NULL,
  p_booking_number text DEFAULT NULL,
  p_limit integer DEFAULT 5,
  p_account_id uuid DEFAULT NULL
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

-- One booking by its full number. The address and special instructions are left
-- out. Returns NULL when there is no such booking.
CREATE OR REPLACE FUNCTION public.assistant_booking_details(p_booking_number text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    SELECT jsonb_build_object(
      'id', k.id,
      'booking_number', k.booking_number,
      'status', k.status,
      'is_completed', public.is_completed(k),
      'created_at', k.created_at,
      'customer', (SELECT u.name FROM public.users u WHERE u.id = k.customer_id),
      'company', (SELECT c.company_name FROM public.companies c WHERE c.id = k.company_id),
      'bodyguards', COALESCE((
        SELECT jsonb_agg(b.name ORDER BY b.name)
        FROM public.bodyguards b WHERE b.id = ANY (k.bodyguard_ids)
      ), '[]'::jsonb),
      'slots', COALESCE((
        SELECT jsonb_agg(DISTINCT jsonb_build_object(
                 'start_date', s.start_date, 'end_date', s.end_date,
                 'start_time', s.start_time, 'end_time', s.end_time, 'hours', s.hours
               ))
        FROM public.booking_slots s WHERE s.booking_id = k.id
      ), '[]'::jsonb),
      'subtotal_amount', k.subtotal_amount,
      'discount_amount', k.discount_amount,
      'tax_amount', k.tax_amount,
      'total_amount', k.total_amount,
      'platform_commission_amount', k.platform_commission_amount,
      'rejection_reason', k.rejection_reason,
      'cancellation_reason', k.cancellation_reason,
      'cancelled_at', k.cancelled_at,
      'cancelled_by', (
        SELECT u.role::text || ' ' || COALESCE(u.name, '')
        FROM public.users u WHERE u.id = k.cancelled_by
      )
    )
    FROM public.bookings k
    WHERE lower(k.booking_number) = lower(btrim(p_booking_number))
  );
END;
$$;

-- Pending and confirmed bookings with work between today and p_days ahead.
CREATE OR REPLACE FUNCTION public.assistant_upcoming_bookings(
  p_days integer DEFAULT 7,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_until date := CURRENT_DATE + LEAST(GREATEST(COALESCE(p_days, 7), 0), 90);
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT k.id, k.booking_number, k.status::text AS status, k.total_amount,
             u.name AS customer_name, c.company_name,
             min(GREATEST(s.start_date, CURRENT_DATE)) AS next_date
      FROM public.bookings k
      JOIN public.booking_slots s ON s.booking_id = k.id
      LEFT JOIN public.users u ON u.id = k.customer_id
      LEFT JOIN public.companies c ON c.id = k.company_id
      WHERE k.status::text IN ('PENDING', 'CONFIRMED')
        AND s.end_date >= CURRENT_DATE
        AND s.start_date <= v_until
      GROUP BY k.id, u.name, c.company_name
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.next_date, m.booking_number)
        FROM (
          SELECT * FROM matches
          ORDER BY next_date, booking_number
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- Ranked by confirmed bookings made in the period. p_kind: CUSTOMER | GUARD |
-- COMPANY. A bodyguard has no amount: one booking can cover several.
CREATE OR REPLACE FUNCTION public.assistant_top_accounts(
  p_kind text,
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
  IF p_kind IS NULL OR p_kind NOT IN ('CUSTOMER', 'GUARD', 'COMPANY') THEN
    RAISE EXCEPTION 'Unknown account kind: %', p_kind USING ERRCODE = '22023';
  END IF;
  RETURN (
    WITH scoped AS (
      SELECT k.customer_id, k.company_id, k.bodyguard_ids, k.total_amount
      FROM public.bookings k
      WHERE k.status = 'CONFIRMED'
        AND (p_from IS NULL OR k.created_at >= p_from)
        AND (p_to IS NULL OR k.created_at < p_to + 1)
    ),
    links AS (
      SELECT customer_id AS id, total_amount AS amount FROM scoped WHERE p_kind = 'CUSTOMER'
      UNION ALL
      SELECT c.user_id, s.total_amount
      FROM scoped s JOIN public.companies c ON c.id = s.company_id
      WHERE p_kind = 'COMPANY'
      UNION ALL
      SELECT COALESCE(b.user_id, b.id), NULL
      FROM scoped s JOIN public.bodyguards b ON b.id = ANY (s.bodyguard_ids)
      WHERE p_kind = 'GUARD'
    ),
    ranked AS (
      SELECT a.kind, a.id, a.name, a.status::text AS status,
             count(*) AS bookings, sum(l.amount) AS amount
      FROM links l
      JOIN public.assistant_accounts() a ON a.id = l.id
      GROUP BY a.kind, a.id, a.name, a.status
      ORDER BY count(*) DESC, sum(l.amount) DESC NULLS LAST, a.name
      LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
    )
    SELECT jsonb_build_object(
      'items', COALESCE(
        jsonb_agg(to_jsonb(r) ORDER BY r.bookings DESC, r.amount DESC NULLS LAST, r.name),
        '[]'::jsonb
      )
    )
    FROM ranked r
  );
END;
$$;

-- Ads by state, newest first. p_state: ACTIVE | DEACTIVE | BLOCKED | EXPIRED,
-- with the same meaning as assistant_ad_overview().
CREATE OR REPLACE FUNCTION public.assistant_ads(
  p_state text DEFAULT NULL,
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
    WITH ads AS (
      SELECT p.id, p.title, p.start_date, p.end_date, p.amount, p.suspension_reason,
             p.created_at, c.company_name,
             CASE
               WHEN p.status <> 'BLOCKED' AND p.end_date < CURRENT_DATE THEN 'EXPIRED'
               ELSE p.status::text
             END AS state
      FROM public.promotions p
      LEFT JOIN public.companies c ON c.id = p.company_id
    ),
    matches AS (SELECT * FROM ads WHERE p_state IS NULL OR state = p_state)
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
