-- ==============================================================================
-- MIGRATION: Ask GuardUp read-only RPCs for transactions and live location
--            sharing. Every function verifies public.assistant_require_admin().
-- ==============================================================================

-- 1. Transaction statistics ----------------------------------------------------
CREATE OR REPLACE FUNCTION public.assistant_transaction_stats(
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_result jsonb;
BEGIN
  PERFORM public.assistant_require_admin();

  WITH scoped AS (
    SELECT
      t.amount,
      t.type,
      t.status,
      t.reason
    FROM public.transactions t
    WHERE (p_from IS NULL OR t.created_at::date >= p_from)
      AND (p_to IS NULL OR t.created_at::date <= p_to)
  )
  SELECT jsonb_build_object(
    'total_count', (SELECT count(*) FROM scoped),
    'admin_earnings', COALESCE((
      SELECT sum(amount)
      FROM scoped
      WHERE type = 'credit'::public.transaction_type
        AND status = 'completed'::public.transaction_status
        AND reason IN (
          'booking_commission'::public.transaction_reason,
          'registration_payment'::public.transaction_reason
        )
    ), 0),
    'by_status', COALESCE((
      SELECT jsonb_object_agg(status::text, cnt)
      FROM (
        SELECT status, count(*) AS cnt
        FROM scoped
        GROUP BY status
      ) s
    ), '{}'::jsonb),
    'volume_by_reason', COALESCE((
      SELECT jsonb_object_agg(reason::text, total_amt)
      FROM (
        SELECT reason, COALESCE(sum(amount), 0) AS total_amt
        FROM scoped
        WHERE status = 'completed'::public.transaction_status
        GROUP BY reason
      ) r
    ), '{}'::jsonb)
  )
  INTO v_result;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.assistant_transaction_stats(date, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.assistant_transaction_stats(date, date) TO authenticated;

-- 2. Transaction listing -------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assistant_transactions(
  p_status text DEFAULT NULL,
  p_reason text DEFAULT NULL,
  p_user_id uuid DEFAULT NULL,
  p_booking_id uuid DEFAULT NULL,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_limit integer := LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20);
  v_total bigint;
  v_items jsonb;
BEGIN
  PERFORM public.assistant_require_admin();

  SELECT count(*)
  INTO v_total
  FROM public.transactions t
  WHERE (p_status IS NULL OR t.status::text = lower(p_status))
    AND (p_reason IS NULL OR t.reason::text = lower(p_reason))
    AND (p_user_id IS NULL OR t.user_id = p_user_id)
    AND (
      p_booking_id IS NULL
      OR (t.reference_type = 'booking'::public.transaction_reference_type AND t.reference_id = p_booking_id)
    )
    AND (p_from IS NULL OR t.created_at::date >= p_from)
    AND (p_to IS NULL OR t.created_at::date <= p_to);

  SELECT COALESCE(jsonb_agg(row_json), '[]'::jsonb)
  INTO v_items
  FROM (
    SELECT jsonb_build_object(
      'id', t.id,
      'user_id', t.user_id,
      'user_name', COALESCE(NULLIF(btrim(u.name), ''), u.email, t.user_id::text),
      'amount', t.amount,
      'currency', t.currency,
      'type', t.type::text,
      'status', t.status::text,
      'reason', t.reason::text,
      'title', t.title,
      'reference_type', t.reference_type::text,
      'reference_id', t.reference_id,
      'gateway', t.gateway,
      'gateway_id', t.gateway_id,
      'created_at', t.created_at
    ) AS row_json
    FROM public.transactions t
    LEFT JOIN public.users u ON u.id = t.user_id
    WHERE (p_status IS NULL OR t.status::text = lower(p_status))
      AND (p_reason IS NULL OR t.reason::text = lower(p_reason))
      AND (p_user_id IS NULL OR t.user_id = p_user_id)
      AND (
        p_booking_id IS NULL
        OR (t.reference_type = 'booking'::public.transaction_reference_type AND t.reference_id = p_booking_id)
      )
      AND (p_from IS NULL OR t.created_at::date >= p_from)
      AND (p_to IS NULL OR t.created_at::date <= p_to)
    ORDER BY t.created_at DESC
    LIMIT v_limit
  ) sub;

  RETURN jsonb_build_object(
    'total', v_total,
    'items', v_items
  );
END;
$$;

REVOKE ALL ON FUNCTION public.assistant_transactions(text, text, uuid, uuid, date, date, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.assistant_transactions(text, text, uuid, uuid, date, date, integer) TO authenticated;

-- 3. Live location shares ------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assistant_location_shares(
  p_booking_id uuid DEFAULT NULL,
  p_active_only boolean DEFAULT true,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_limit integer := LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20);
  v_total bigint;
  v_items jsonb;
BEGIN
  PERFORM public.assistant_require_admin();

  SELECT count(*)
  INTO v_total
  FROM public.booking_location_shares s
  WHERE (p_booking_id IS NULL OR s.booking_id = p_booking_id)
    AND (
      NOT COALESCE(p_active_only, true)
      OR (s.status = 'approved'::public.shared_location_status AND s.expires_at > NOW())
    );

  SELECT COALESCE(jsonb_agg(row_json), '[]'::jsonb)
  INTO v_items
  FROM (
    SELECT jsonb_build_object(
      'id', s.id,
      'booking_id', s.booking_id,
      'booking_number', b.booking_number,
      'booking_address', b.address,
      'bodyguard_id', s.bodyguard_id,
      'guard_name', COALESCE(NULLIF(btrim(u.name), ''), 'Guard'),
      'status', s.status::text,
      'lat', s.lat,
      'lng', s.lng,
      'position_updated_at', s.position_updated_at,
      'expires_at', s.expires_at
    ) AS row_json
    FROM public.booking_location_shares s
    JOIN public.bookings b ON b.id = s.booking_id
    JOIN public.bodyguards bg ON bg.id = s.bodyguard_id
    LEFT JOIN public.users u ON u.id = bg.user_id
    WHERE (p_booking_id IS NULL OR s.booking_id = p_booking_id)
      AND (
        NOT COALESCE(p_active_only, true)
        OR (s.status = 'approved'::public.shared_location_status AND s.expires_at > NOW())
      )
    ORDER BY s.position_updated_at DESC NULLS LAST, s.updated_at DESC
    LIMIT v_limit
  ) sub;

  RETURN jsonb_build_object(
    'total', v_total,
    'items', v_items
  );
END;
$$;

REVOKE ALL ON FUNCTION public.assistant_location_shares(uuid, boolean, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.assistant_location_shares(uuid, boolean, integer) TO authenticated;
