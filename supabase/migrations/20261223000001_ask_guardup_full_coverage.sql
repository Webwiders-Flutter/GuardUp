-- ==============================================================================
-- MIGRATION: Ask GuardUp covers every finished feature
--
-- Same rules as 20261208000000_ask_guardup_read_functions.sql: STABLE,
-- SECURITY INVOKER, super admin only, and no emails, phone numbers, addresses,
-- bank details or file URLs of users in results.
--
-- Corrected:
--   * SUBADMIN users are staff, so they are no longer listed as accounts.
--   * Booking value, commission and rankings count CONFIRMED and COMPLETED
--     bookings ("accepted"). A finished booking used to drop out.
--   * Money per transaction reason is counted once. A fee is stored twice, as
--     the payer's debit and the admin's credit.
--   * Admin earnings use the formula of get_admin_total_earnings().
--   * Transactions no longer return an email or gateway id, and location
--     shares no longer return the booking address.
-- New: withdrawals, wallet balances, reviews, memberships, admin team, missing
-- refunds and "what needs attention".
--
-- Full write-up: documentation/ask_guardup.md
-- ==============================================================================

-- 1. WITHDRAWAL REQUESTS ACCESS ------------------------------------------------
-- Staff with WITHDRAWALS/READ already get every request, with its bank details,
-- from list_withdrawal_requests(). This lets a SECURITY INVOKER function read
-- the same rows, and gives nobody new access.
DROP POLICY IF EXISTS "Staff can view withdrawal requests" ON public.withdrawal_requests;
CREATE POLICY "Staff can view withdrawal requests"
  ON public.withdrawal_requests FOR SELECT TO authenticated
  USING ((SELECT public.has_permission('WITHDRAWALS', 'READ')));

-- 2. SHARED PIECES --------------------------------------------------------------
-- One row per customer, bodyguard and company; staff are not accounts.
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
  WHERE u.role IN ('CUSTOMER', 'GUARD', 'COMPANY') AND public.is_admin()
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

-- Platform earnings in a period. Same formula as get_admin_total_earnings():
-- the admin's completed credits, less the discounts the platform paid for.
CREATE OR REPLACE FUNCTION public.assistant_admin_earnings(
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
RETURNS numeric
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT COALESCE(sum(
    CASE
      WHEN t.type = 'credit' THEN t.amount
      WHEN t.type = 'debit' AND t.reason = 'booking_commission' THEN -t.amount
      ELSE 0
    END
  ), 0)
  FROM public.transactions t
  JOIN public.users u ON u.id = t.user_id
  WHERE public.is_admin()
    AND u.role = 'ADMIN'
    AND t.status = 'completed'
    AND (p_from IS NULL OR t.created_at >= p_from)
    AND (p_to IS NULL OR t.created_at < p_to + 1);
$$;

-- Wallet balance of every bodyguard and company with an account. Same formula
-- as wallet_balance_for(), which only the service role may call. Keep in step.
CREATE OR REPLACE FUNCTION public.assistant_wallets()
RETURNS TABLE (user_id uuid, balance numeric)
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT u.id,
         COALESCE(sum(
           CASE
             WHEN t.reference_type = 'booking'
               THEN CASE WHEN t.type = 'credit' THEN t.amount ELSE -t.amount END
             WHEN t.reference_type = 'withdrawal' THEN -t.amount
             ELSE 0
           END
         ), 0)
  FROM public.users u
  LEFT JOIN public.transactions t ON t.user_id = u.id AND t.status = 'completed'
  WHERE public.is_admin() AND u.role IN ('GUARD', 'COMPANY')
  GROUP BY u.id;
$$;

-- Bookings the customer paid for that ended without the service, and without a
-- refund. The last 10 minutes are left out: that refund may still be running.
CREATE OR REPLACE FUNCTION public.assistant_unrefunded_bookings()
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT k.*
  FROM public.bookings k
  WHERE public.is_admin()
    AND k.status IN ('REJECTED', 'CANCELLED', 'EXPIRED')
    AND k.updated_at < now() - interval '10 minutes'
    AND EXISTS (
      SELECT 1 FROM public.transactions t
      WHERE t.reference_type = 'booking' AND t.reference_id = k.id
        AND t.reason = 'booking_payment' AND t.status = 'completed'
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.transactions t
      WHERE t.reference_type = 'booking' AND t.reference_id = k.id
        AND t.reason = 'booking_refund' AND t.status = 'completed'
    );
$$;

-- 3. BOOKINGS -------------------------------------------------------------------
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
      SELECT k.status, k.total_amount, k.platform_commission_amount,
             k.status IN ('CONFIRMED', 'COMPLETED') AS accepted
      FROM public.bookings k
      WHERE (p_from IS NULL OR k.created_at >= p_from)
        AND (p_to IS NULL OR k.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'counts', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
        FROM (SELECT status::text AS status, count(*) AS total FROM scoped GROUP BY status) t
      ), '[]'::jsonb),
      'accepted_value', (SELECT COALESCE(sum(total_amount), 0) FROM scoped WHERE accepted),
      'accepted_commission',
        (SELECT COALESCE(sum(platform_commission_amount), 0) FROM scoped WHERE accepted)
    )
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
               count(*) FILTER (WHERE k.accepted) AS accepted,
               COALESCE(sum(k.total_amount) FILTER (WHERE k.accepted), 0) AS accepted_value,
               COALESCE(sum(k.platform_commission_amount) FILTER (WHERE k.accepted), 0)
                 AS commission
        FROM (
          SELECT b.created_at, b.total_amount, b.platform_commission_amount,
                 b.status IN ('CONFIRMED', 'COMPLETED') AS accepted
          FROM public.bookings b
          WHERE b.created_at >= v_from
            AND (p_to IS NULL OR b.created_at < p_to + 1)
        ) k
        GROUP BY 1
        ORDER BY 1 DESC
        LIMIT 31
      ) t
    ), '[]'::jsonb)
  );
END;
$$;

-- One booking by its full number, with its payment, refund and review. The
-- address and special instructions are left out. The Edge Function shows
-- review_text to the admin but does not send it to the model. Returns NULL when
-- there is no such booking.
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
      -- True as soon as the work has ended; the status follows within the hour.
      'is_completed', k.status = 'COMPLETED' OR public.is_completed(k),
      'created_at', k.created_at,
      'timezone', k.timezone,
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
      'platform_commission_amount', k.platform_commission_amount
    ) || jsonb_build_object(
      'paid_amount', money.paid,
      'refunded_amount', money.refunded,
      'refunded_at', money.refunded_at,
      'provider_earnings', money.payout,
      'is_refund_missing', EXISTS (
        SELECT 1 FROM public.assistant_unrefunded_bookings() m WHERE m.id = k.id
      ),
      'review_rating', r.rating,
      'review_text', r.review_text,
      'rejection_reason', k.rejection_reason,
      'cancellation_reason', k.cancellation_reason,
      'cancelled_at', k.cancelled_at,
      'cancelled_by', (
        SELECT u.role::text || ' ' || COALESCE(u.name, '')
        FROM public.users u WHERE u.id = k.cancelled_by
      )
    )
    FROM public.bookings k
    LEFT JOIN public.reviews r ON r.booking_id = k.id
    CROSS JOIN LATERAL (
      SELECT COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'booking_payment'), 0) AS paid,
             COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'booking_refund'), 0) AS refunded,
             max(t.created_at) FILTER (WHERE t.reason = 'booking_refund') AS refunded_at,
             COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'booking_payout'), 0) AS payout
      FROM public.transactions t
      WHERE t.reference_type = 'booking' AND t.reference_id = k.id AND t.status = 'completed'
    ) money
    WHERE lower(k.booking_number) = lower(btrim(p_booking_number))
  );
END;
$$;

-- Paid bookings that were rejected, cancelled or expired without a refund.
CREATE OR REPLACE FUNCTION public.assistant_missing_refunds(p_limit integer DEFAULT 5)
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
      FROM public.assistant_unrefunded_bookings() k
      LEFT JOIN public.users u ON u.id = k.customer_id
      LEFT JOIN public.companies c ON c.id = k.company_id
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'amount', (SELECT COALESCE(sum(total_amount), 0) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.created_at)
        FROM (
          SELECT * FROM matches
          ORDER BY created_at
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- 4. RANKING --------------------------------------------------------------------
-- p_kind: CUSTOMER | GUARD | COMPANY. p_by: BOOKINGS (accepted bookings made in
-- the period), VALUE (their value; not for bodyguards, one booking can cover
-- several), RATING or LOWEST_RATING (average of the reviews written in the
-- period; not for customers).
DROP FUNCTION IF EXISTS public.assistant_top_accounts(text, date, date, integer);
CREATE OR REPLACE FUNCTION public.assistant_top_accounts(
  p_kind text,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL,
  p_limit integer DEFAULT 5,
  p_by text DEFAULT 'BOOKINGS'
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_by text := COALESCE(p_by, 'BOOKINGS');
  v_limit integer := LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20);
BEGIN
  PERFORM public.assistant_require_admin();
  IF p_kind IS NULL OR p_kind NOT IN ('CUSTOMER', 'GUARD', 'COMPANY') THEN
    RAISE EXCEPTION 'Unknown account kind: %', p_kind USING ERRCODE = '22023';
  END IF;
  IF v_by NOT IN ('BOOKINGS', 'VALUE', 'RATING', 'LOWEST_RATING')
     OR (v_by = 'VALUE' AND p_kind = 'GUARD')
     OR (v_by IN ('RATING', 'LOWEST_RATING') AND p_kind = 'CUSTOMER') THEN
    RAISE EXCEPTION 'Cannot rank % by %', p_kind, p_by USING ERRCODE = '22023';
  END IF;

  IF v_by IN ('RATING', 'LOWEST_RATING') THEN
    RETURN (
      WITH links AS (
        SELECT COALESCE(b.user_id, b.id) AS id, r.rating
        FROM public.reviews r JOIN public.bodyguards b ON b.id = ANY (r.bodyguard_ids)
        WHERE p_kind = 'GUARD'
          AND (p_from IS NULL OR r.created_at >= p_from)
          AND (p_to IS NULL OR r.created_at < p_to + 1)
        UNION ALL
        SELECT c.user_id, r.rating
        FROM public.reviews r JOIN public.companies c ON c.id = r.company_id
        WHERE p_kind = 'COMPANY'
          AND (p_from IS NULL OR r.created_at >= p_from)
          AND (p_to IS NULL OR r.created_at < p_to + 1)
      ),
      rated AS (
        SELECT a.kind, a.id, a.name, a.status::text AS status,
               round(avg(l.rating), 1) AS rating, count(*) AS reviews
        FROM links l
        JOIN public.assistant_accounts() a ON a.id = l.id
        WHERE a.status <> 'DELETED'
        GROUP BY a.kind, a.id, a.name, a.status
      ),
      ranked AS (
        SELECT r.*, row_number() OVER (
                 ORDER BY CASE WHEN v_by = 'RATING' THEN -r.rating ELSE r.rating END,
                          r.reviews DESC, r.name
               ) AS place
        FROM rated r
      )
      SELECT jsonb_build_object('items', COALESCE(
        jsonb_agg(to_jsonb(r) - 'place' ORDER BY r.place), '[]'::jsonb
      ))
      FROM ranked r
      WHERE r.place <= v_limit
    );
  END IF;

  RETURN (
    WITH scoped AS (
      SELECT k.customer_id, k.company_id, k.bodyguard_ids, k.total_amount
      FROM public.bookings k
      WHERE k.status IN ('CONFIRMED', 'COMPLETED')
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
    totals AS (
      SELECT a.kind, a.id, a.name, a.status::text AS status,
             count(*) AS bookings, sum(l.amount) AS amount
      FROM links l
      JOIN public.assistant_accounts() a ON a.id = l.id
      GROUP BY a.kind, a.id, a.name, a.status
    ),
    ranked AS (
      SELECT t.*, row_number() OVER (
               ORDER BY CASE WHEN v_by = 'VALUE' THEN t.amount END DESC NULLS LAST,
                        t.bookings DESC, t.amount DESC NULLS LAST, t.name
             ) AS place
      FROM totals t
    )
    SELECT jsonb_build_object('items', COALESCE(
      jsonb_agg(to_jsonb(r) - 'place' ORDER BY r.place), '[]'::jsonb
    ))
    FROM ranked r
    WHERE r.place <= v_limit
  );
END;
$$;

-- 5. MONEY ----------------------------------------------------------------------
-- Accepted bookings by the day they were made, and what the platform received
-- (completed payments) in the same period.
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
             'accepted_bookings', count(*),
             'booking_value', COALESCE(sum(k.total_amount), 0),
             'commission', COALESCE(sum(k.platform_commission_amount), 0),
             'tax', COALESCE(sum(k.tax_amount), 0),
             'discount', COALESCE(sum(k.discount_amount), 0)
           )
    FROM public.bookings k
    WHERE k.status IN ('CONFIRMED', 'COMPLETED')
      AND (p_from IS NULL OR k.created_at >= p_from)
      AND (p_to IS NULL OR k.created_at < p_to + 1)
  ) || (
    -- The payer's debit; the admin's credit is the same money again.
    SELECT jsonb_build_object(
             'advertisement_fees',
               COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'promotion_payment'), 0),
             'membership_fees',
               COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'membership_payment'), 0),
             'registration_fees',
               COALESCE(sum(t.amount) FILTER (WHERE t.reason = 'registration_payment'), 0)
           )
    FROM public.transactions t
    WHERE t.type = 'debit' AND t.status = 'completed'
      AND (p_from IS NULL OR t.created_at >= p_from)
      AND (p_to IS NULL OR t.created_at < p_to + 1)
  ) || jsonb_build_object('platform_earnings', public.assistant_admin_earnings(p_from, p_to));
END;
$$;

-- total_count and by_status count rows, like the Transactions page.
-- volume_by_reason is completed money, counted once: the user's side of a
-- payment, and for booking_commission the admin's credits less debits.
CREATE OR REPLACE FUNCTION public.assistant_transaction_stats(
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
      SELECT t.amount, t.type, t.status::text AS status, t.reason::text AS reason,
             COALESCE(u.role = 'ADMIN', false) AS is_platform
      FROM public.transactions t
      LEFT JOIN public.users u ON u.id = t.user_id
      WHERE (p_from IS NULL OR t.created_at >= p_from)
        AND (p_to IS NULL OR t.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'total_count', (SELECT count(*) FROM scoped),
      'admin_earnings', public.assistant_admin_earnings(p_from, p_to),
      'by_status', COALESCE((
        SELECT jsonb_object_agg(s.status, s.total)
        FROM (SELECT status, count(*) AS total FROM scoped GROUP BY status) s
      ), '{}'::jsonb),
      'volume_by_reason', COALESCE((
        SELECT jsonb_object_agg(r.reason, r.total)
        FROM (
          SELECT reason,
                 sum(CASE WHEN reason = 'booking_commission' AND type = 'debit'
                       THEN -amount ELSE amount END) AS total
          FROM scoped
          WHERE status = 'completed' AND is_platform = (reason = 'booking_commission')
          GROUP BY reason
        ) r
      ), '{}'::jsonb)
    )
  );
END;
$$;

-- user_kind is ADMIN for the platform's own side of a payment.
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
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT t.id, t.user_id, u.role::text AS user_kind,
             CASE WHEN u.role = 'ADMIN' THEN 'GuardUp'
                  ELSE COALESCE(a.name, 'Unnamed') END AS user_name,
             t.amount, t.type::text AS type, t.status::text AS status,
             t.reason::text AS reason, t.title, t.rejection_reason,
             t.reference_type::text AS reference_type, t.reference_id, t.created_at
      FROM public.transactions t
      LEFT JOIN public.users u ON u.id = t.user_id
      LEFT JOIN public.assistant_accounts() a ON a.id = t.user_id
      WHERE (p_status IS NULL OR t.status::text = lower(p_status))
        AND (p_reason IS NULL OR t.reason::text = lower(p_reason))
        AND (p_user_id IS NULL OR t.user_id = p_user_id)
        AND (p_booking_id IS NULL
             OR (t.reference_type = 'booking' AND t.reference_id = p_booking_id))
        AND (p_from IS NULL OR t.created_at >= p_from)
        AND (p_to IS NULL OR t.created_at < p_to + 1)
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

-- 6. WITHDRAWALS AND WALLETS ----------------------------------------------------
CREATE OR REPLACE FUNCTION public.assistant_withdrawal_stats(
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
      SELECT w.status::text AS status, w.amount, w.created_at
      FROM public.withdrawal_requests w
      WHERE (p_from IS NULL OR w.created_at >= p_from)
        AND (p_to IS NULL OR w.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'counts', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.status)
        FROM (
          SELECT status, count(*) AS total, sum(amount) AS amount FROM scoped GROUP BY status
        ) t
      ), '[]'::jsonb),
      'oldest_pending_at', (SELECT min(created_at) FROM scoped WHERE status = 'pending')
    )
  );
END;
$$;

-- Newest first. No bank details: the admin reads those on the Withdrawals page.
CREATE OR REPLACE FUNCTION public.assistant_withdrawals(
  p_status text DEFAULT NULL,
  p_account_id uuid DEFAULT NULL,
  p_request_number text DEFAULT NULL,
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
      SELECT w.id, w.request_number, w.amount, w.status::text AS status, w.rejection_reason,
             w.created_at, w.processed_at,
             (SELECT p.name FROM public.users p WHERE p.id = w.processed_by) AS processed_by,
             w.user_id AS account_id, a.kind AS account_kind,
             COALESCE(a.name, 'Unnamed') AS account_name
      FROM public.withdrawal_requests w
      LEFT JOIN public.assistant_accounts() a ON a.id = w.user_id
      WHERE (p_status IS NULL OR w.status::text = lower(p_status))
        AND (p_account_id IS NULL OR w.user_id = p_account_id)
        AND (p_request_number IS NULL
             OR strpos(lower(w.request_number), lower(btrim(p_request_number))) > 0)
        AND (p_from IS NULL OR w.created_at >= p_from)
        AND (p_to IS NULL OR w.created_at < p_to + 1)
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

-- What the platform still owes: positive balances, highest first.
CREATE OR REPLACE FUNCTION public.assistant_wallet_balances(p_limit integer DEFAULT 5)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT a.kind, a.id, a.name, a.status::text AS status, w.balance
      FROM public.assistant_wallets() w
      JOIN public.assistant_accounts() a ON a.id = w.user_id
      WHERE w.balance > 0
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'total_balance', (SELECT COALESCE(sum(balance), 0) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) ORDER BY m.balance DESC, m.name)
        FROM (
          SELECT * FROM matches
          ORDER BY balance DESC, name
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- 7. REVIEWS --------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assistant_review_stats(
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
      SELECT r.rating
      FROM public.reviews r
      WHERE (p_from IS NULL OR r.created_at >= p_from)
        AND (p_to IS NULL OR r.created_at < p_to + 1)
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM scoped),
      'average', (SELECT round(avg(rating), 1) FROM scoped),
      'by_rating', (
        SELECT jsonb_agg(jsonb_build_object(
                 'rating', s.stars,
                 'total', (SELECT count(*) FROM scoped WHERE rating = s.stars)
               ) ORDER BY s.stars DESC)
        FROM generate_series(1, 5) AS s (stars)
      )
    )
  );
END;
$$;

-- Newest first. p_account_id is the customer who wrote it, or the bodyguard or
-- company it is about. The Edge Function shows review_text to the admin but
-- does not send it to the model.
CREATE OR REPLACE FUNCTION public.assistant_reviews(
  p_account_id uuid DEFAULT NULL,
  p_booking_number text DEFAULT NULL,
  p_min_rating integer DEFAULT NULL,
  p_max_rating integer DEFAULT NULL,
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
      SELECT r.id, r.rating, r.review_text, r.created_at, r.customer_name,
             r.booking_id, k.booking_number, c.company_name,
             COALESCE((
               SELECT jsonb_agg(b.name ORDER BY b.name)
               FROM public.bodyguards b WHERE b.id = ANY (r.bodyguard_ids)
             ), '[]'::jsonb) AS bodyguards
      FROM public.reviews r
      LEFT JOIN public.bookings k ON k.id = r.booking_id
      LEFT JOIN public.companies c ON c.id = r.company_id
      WHERE (p_account_id IS NULL
             OR r.customer_id = p_account_id
             OR c.user_id = p_account_id
             OR EXISTS (
               SELECT 1 FROM public.bodyguards b
               WHERE b.id = ANY (r.bodyguard_ids)
                 AND (b.id = p_account_id OR b.user_id = p_account_id)
             ))
        AND (p_booking_number IS NULL
             OR strpos(lower(k.booking_number), lower(btrim(p_booking_number))) > 0)
        AND (p_min_rating IS NULL OR r.rating >= p_min_rating)
        AND (p_max_rating IS NULL OR r.rating <= p_max_rating)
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

-- 8. MEMBERSHIPS ----------------------------------------------------------------
-- Every purchased membership with its state today. Days are UTC, end_date is
-- the last day included (see documentation/membership_plans.md).
CREATE OR REPLACE FUNCTION public.assistant_membership_rows()
RETURNS TABLE (
  id uuid, user_id uuid, plan text, amount numeric,
  start_date date, end_date date, created_at timestamptz, state text
)
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT m.id, m.user_id,
         COALESCE(NULLIF(btrim(m.plan_snapshot ->> 'name'), ''), 'Membership'),
         m.amount, m.start_date, m.end_date, m.created_at,
         CASE
           WHEN m.status = 'upgraded' THEN 'UPGRADED'
           WHEN m.status = 'refunded' THEN 'REFUNDED'
           WHEN m.end_date < d.today THEN 'EXPIRED'
           WHEN m.start_date > d.today THEN 'SCHEDULED'
           ELSE 'ACTIVE'
         END
  FROM public.user_memberships m
  CROSS JOIN (SELECT (now() AT TIME ZONE 'UTC')::date AS today) d
  WHERE public.is_admin();
$$;

-- active, by_plan and expiring_in_7_days are as of today; purchases are in the
-- period.
CREATE OR REPLACE FUNCTION public.assistant_membership_stats(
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
    WITH members AS (SELECT * FROM public.assistant_membership_rows())
    SELECT jsonb_build_object(
      'active', (SELECT count(*) FROM members WHERE state = 'ACTIVE'),
      'expiring_in_7_days', (
        SELECT count(*) FROM members
        WHERE state = 'ACTIVE' AND end_date <= (now() AT TIME ZONE 'UTC')::date + 7
      ),
      'by_plan', COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.total DESC, t.plan)
        FROM (
          SELECT plan, count(*) AS total FROM members WHERE state = 'ACTIVE' GROUP BY plan
        ) t
      ), '[]'::jsonb)
    ) || (
      SELECT jsonb_build_object(
               'purchases', count(*), 'purchase_amount', COALESCE(sum(m.amount), 0)
             )
      FROM members m
      WHERE (p_from IS NULL OR m.created_at >= p_from)
        AND (p_to IS NULL OR m.created_at < p_to + 1)
    )
  );
END;
$$;

-- p_state: ACTIVE | EXPIRING (active and ending within p_days) | EXPIRED |
-- UPGRADED | REFUNDED | SCHEDULED. Expiring ones are soonest first, the rest
-- newest first.
CREATE OR REPLACE FUNCTION public.assistant_memberships(
  p_state text DEFAULT NULL,
  p_account_id uuid DEFAULT NULL,
  p_plan text DEFAULT NULL,
  p_days integer DEFAULT 7,
  p_limit integer DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_until date := (now() AT TIME ZONE 'UTC')::date
    + LEAST(GREATEST(COALESCE(p_days, 7), 0), 365);
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN (
    WITH matches AS (
      SELECT m.id, m.user_id AS account_id, a.name AS account_name, m.plan, m.amount,
             m.start_date, m.end_date, m.state,
             row_number() OVER (
               ORDER BY CASE WHEN p_state = 'EXPIRING' THEN m.end_date END,
                        m.created_at DESC, m.id
             ) AS place
      FROM public.assistant_membership_rows() m
      JOIN public.assistant_accounts() a ON a.id = m.user_id
      WHERE (p_state IS NULL
             OR m.state = p_state
             OR (p_state = 'EXPIRING' AND m.state = 'ACTIVE' AND m.end_date <= v_until))
        AND (p_account_id IS NULL OR m.user_id = p_account_id)
        AND (p_plan IS NULL OR strpos(lower(m.plan), lower(btrim(p_plan))) > 0)
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) - 'place' ORDER BY m.place)
        FROM matches m
        WHERE m.place <= LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- 9. ACCOUNT SUMMARY ------------------------------------------------------------
-- Adds money, membership, reviews and reports to the summary.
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
    'review_count', COALESCE(v_guard.review_count, v_company.review_count),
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
    ), '[]'::jsonb)
  ) || (
    SELECT jsonb_build_object(
             'booking_count', count(*),
             'completed_booking_count', count(*) FILTER (WHERE k.status = 'COMPLETED')
           )
    FROM public.bookings k
    WHERE CASE v_account.kind
            WHEN 'CUSTOMER' THEN k.customer_id = p_id
            WHEN 'COMPANY' THEN k.company_id = v_company.id
            ELSE v_guard.id = ANY (k.bodyguard_ids)
          END
  ) || jsonb_build_object(
    -- NULL for customers and company bodyguards: they have no wallet.
    'wallet_balance', (
      SELECT w.balance FROM public.assistant_wallets() w WHERE w.user_id = p_id
    ),
    'pending_withdrawal', (
      SELECT jsonb_build_object('request_number', w.request_number, 'amount', w.amount,
                                'requested_at', w.created_at)
      FROM public.withdrawal_requests w
      WHERE w.user_id = p_id AND w.status = 'pending'
    ),
    'registration_fee_paid', (
      SELECT sum(t.amount) FROM public.transactions t
      WHERE t.user_id = p_id AND t.reason = 'registration_payment'
        AND t.type = 'debit' AND t.status = 'completed'
    ),
    'current_membership', (
      SELECT jsonb_build_object('plan', m.plan, 'start_date', m.start_date,
                                'end_date', m.end_date)
      FROM public.assistant_membership_rows() m
      WHERE m.user_id = p_id AND m.state = 'ACTIVE'
      ORDER BY m.end_date DESC
      LIMIT 1
    ),
    'reports_against', (
      SELECT count(*) FROM public.user_reports r WHERE r.reported_user_id = p_id
    ),
    'open_reports_against', (
      SELECT count(*) FROM public.user_reports r
      WHERE r.reported_user_id = p_id AND r.status IN ('PENDING', 'IN_REVIEW')
    )
  );
END;
$$;

-- 10. LIVE LOCATION -------------------------------------------------------------
-- Without the booking address. The Edge Function shows the coordinates to the
-- admin but does not send them to the model.
CREATE OR REPLACE FUNCTION public.assistant_location_shares(
  p_booking_id uuid DEFAULT NULL,
  p_active_only boolean DEFAULT true,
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
      SELECT s.id, s.booking_id, k.booking_number, s.bodyguard_id,
             COALESCE(NULLIF(btrim(b.name), ''), 'Unnamed') AS guard_name,
             s.status::text AS status, s.lat, s.lng, s.position_updated_at, s.expires_at,
             s.updated_at
      FROM public.booking_location_shares s
      JOIN public.bookings k ON k.id = s.booking_id
      JOIN public.bodyguards b ON b.id = s.bodyguard_id
      WHERE (p_booking_id IS NULL OR s.booking_id = p_booking_id)
        AND (NOT COALESCE(p_active_only, true)
             OR (s.status = 'approved' AND s.expires_at > now()))
    )
    SELECT jsonb_build_object(
      'total', (SELECT count(*) FROM matches),
      'items', COALESCE((
        SELECT jsonb_agg(to_jsonb(m) - 'updated_at'
                         ORDER BY m.position_updated_at DESC NULLS LAST, m.updated_at DESC)
        FROM (
          SELECT * FROM matches
          ORDER BY position_updated_at DESC NULLS LAST, updated_at DESC
          LIMIT LEAST(GREATEST(COALESCE(p_limit, 5), 1), 20)
        ) m
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- 11. SETTINGS, TEAM AND ATTENTION ----------------------------------------------
-- The support contact is the platform's own, shown to everyone in the apps.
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
             minimum_hourly_rate, maximum_hourly_rate, ad_fee,
             minimum_booking_hours, max_booking_days, default_start_hour, default_end_hour,
             booking_expiry_reminder_hours, min_withdraw_amount,
             remind_expiry_before, extended_buffer_days,
             is_under_maintenance,
             latest_ios_version, minimum_ios_version,
             latest_android_version, minimum_android_version,
             support_email, support_call_phone_number, support_whatsapp_phone_number,
             support_hours
      FROM public.admin_settings
      LIMIT 1
    ) s
  );
END;
$$;

-- Admin roles with what they allow, and the sub-admins. Names only.
CREATE OR REPLACE FUNCTION public.assistant_team()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN jsonb_build_object(
    'roles', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'name', r.name,
               'description', r.description,
               'sub_admins', (
                 SELECT count(*) FROM public.users u
                 WHERE u.admin_role_id = r.id AND u.status <> 'DELETED'
               ),
               'permissions', COALESCE((
                 SELECT jsonb_object_agg(g.resource, g.actions)
                 FROM (
                   SELECT p.resource::text AS resource,
                          jsonb_agg(p.action::text ORDER BY p.action) AS actions
                   FROM public.permissions p
                   WHERE p.admin_role_id = r.id
                   GROUP BY p.resource
                 ) g
               ), '{}'::jsonb)
             ) ORDER BY r.name)
      FROM public.admin_roles r
    ), '[]'::jsonb),
    'sub_admins', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'name', COALESCE(NULLIF(btrim(u.name), ''), 'Unnamed'),
               'role', r.name,
               'status', u.status,
               'created_at', u.created_at
             ) ORDER BY u.name)
      FROM public.users u
      LEFT JOIN public.admin_roles r ON r.id = u.admin_role_id
      WHERE u.role = 'SUBADMIN' AND u.status <> 'DELETED'
    ), '[]'::jsonb)
  );
END;
$$;

-- Everything waiting for the admin, as counts.
CREATE OR REPLACE FUNCTION public.assistant_attention()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
BEGIN
  PERFORM public.assistant_require_admin();
  RETURN jsonb_build_object(
    'pending_approvals', public.assistant_pending_approvals(NULL, 1) -> 'total',
    'resubmitted_documents', public.assistant_document_issues('RESUBMITTED', 30, 1) -> 'total',
    'open_reports', (
      SELECT count(*) FROM public.user_reports WHERE status IN ('PENDING', 'IN_REVIEW')
    ),
    'pending_withdrawals', (
      SELECT count(*) FROM public.withdrawal_requests WHERE status = 'pending'
    ),
    'pending_withdrawal_amount', (
      SELECT COALESCE(sum(amount), 0) FROM public.withdrawal_requests WHERE status = 'pending'
    ),
    'open_support_requests', (
      SELECT count(*) FROM public.contact_us WHERE status IN ('PENDING', 'IN_PROGRESS')
    ),
    'missing_refunds', (SELECT count(*) FROM public.assistant_unrefunded_bookings())
  );
END;
$$;

-- 12. GRANTS --------------------------------------------------------------------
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
