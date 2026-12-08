-- ==============================================================================
-- MIGRATION: Hide blocked accounts from customer listings
--
-- Full write-up: documentation/user_blocks.md
--
-- While either of two accounts has blocked the other, the customer no longer
-- finds that company, its guards or that solo guard in listings. Records stay
-- readable (no RLS change), so existing bookings and chats still show names.
-- ==============================================================================

-- Computed fields: `is_blocked_for_me = false` is the listing filter.
CREATE OR REPLACE FUNCTION public.is_blocked_for_me(public.companies)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_blocked_between(auth.uid(), $1.user_id);
$$;

-- A company-managed guard has no account: the company's block applies.
CREATE OR REPLACE FUNCTION public.is_blocked_for_me(public.bodyguards)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_blocked_between(
    auth.uid(),
    COALESCE(
      $1.user_id,
      (SELECT c.user_id FROM public.companies c WHERE c.id = $1.company_id)
    )
  );
$$;

REVOKE EXECUTE ON FUNCTION public.is_blocked_for_me(public.companies) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.is_blocked_for_me(public.bodyguards) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_blocked_for_me(public.companies) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.is_blocked_for_me(public.bodyguards) TO authenticated, service_role;

-- Slot search: PostgREST cannot filter an RPC result on a computed field, so
-- the check is inside the function.
CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(
  p_slots jsonb,
  p_exclude_expired_documents boolean DEFAULT false
)
RETURNS SETOF public.bodyguards
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE
    (
      g.user_id = auth.uid()
      OR (g.company_id IS NOT NULL AND g.company_id = public.my_company_id())
      OR public.is_admin()
      OR public.is_bodyguard_listed(g.id)
    )
    AND NOT public.is_blocked_for_me(g)
    AND (
      NOT COALESCE(p_exclude_expired_documents, false)
      OR NOT EXISTS (
        SELECT 1
        FROM public.user_documents d
        WHERE (
            d.bodyguard_id = g.id
            OR (g.user_id IS NOT NULL AND d.user_id = g.user_id)
          )
          AND d.is_lifetime = false
          AND d.valid_till IS NOT NULL
          AND d.valid_till < CURRENT_DATE
      )
    )
    AND NOT EXISTS (
      SELECT 1
      FROM jsonb_to_recordset(COALESCE(p_slots, '[]'::jsonb))
        AS s(date date, start_time time, end_time time)
      WHERE NOT EXISTS (
          SELECT 1
          FROM public.listing_availabilities(g) a
          WHERE lower(trim(a.day_of_week)) = lower(trim(to_char(s.date, 'Day')))
            AND public.slot_covers_range(
              a.is_available, a.from_time, a.to_time, s.start_time, s.end_time
            )
        )
        OR EXISTS (
          SELECT 1
          FROM public.booking_slots bs
          JOIN public.bookings b ON b.id = bs.booking_id
          WHERE b.status = 'CONFIRMED'::public.booking_status
            AND bs.bodyguard_id = g.id
            AND bs.start_date <= s.date
            AND bs.end_date >= s.date
            AND bs.start_time < s.end_time
            AND bs.end_time > s.start_time
        )
    );
$$;

-- Home ad slider.
CREATE OR REPLACE FUNCTION public.get_random_live_promotions(
  p_limit INTEGER DEFAULT 5
)
RETURNS SETOF public.promotions
LANGUAGE sql
VOLATILE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT p.*
  FROM public.promotions p
  JOIN public.companies c ON c.id = p.company_id
  WHERE p.status = 'ACTIVE'
    AND (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
      BETWEEN p.start_date AND p.end_date
    AND public.account_status(c) = 'ACTIVE'
    AND NOT public.has_expired_documents(c)
    AND NOT public.is_blocked_for_me(c)
  ORDER BY random()
  LIMIT LEAST(GREATEST(p_limit, 0), 20);
$$;

NOTIFY pgrst, 'reload schema';
