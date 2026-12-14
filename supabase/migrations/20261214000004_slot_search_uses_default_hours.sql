-- =============================================================================
-- MIGRATION: The slot search uses the default hours
--
-- Some databases ran an earlier draft of 20261214000002 under the same version,
-- so they never got the daily-window slot search and the company guard list
-- ignored the default hours. Safe to run on any database.
-- =============================================================================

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
      -- A night shift ("22:00" to "06:00") ends on the next day.
      CROSS JOIN LATERAL (
        SELECT
          s.date + s.start_time AS starts,
          s.date + s.end_time
            + CASE WHEN s.end_time <= s.start_time THEN interval '1 day' ELSE interval '0' END AS ends
      ) w
      WHERE NOT public.bodyguard_covers(g, w.starts, w.ends)
        OR EXISTS (
          SELECT 1
          FROM public.booking_slots bs
          JOIN public.bookings b ON b.id = bs.booking_id
          WHERE b.status = 'CONFIRMED'::public.booking_status
            AND bs.bodyguard_id = g.id
            AND (bs.start_date + bs.start_time) < w.ends
            AND (bs.end_date + bs.end_time) > w.starts
        )
    );
$$;

-- Left over from the draft.
DROP FUNCTION IF EXISTS public.bodyguards_free_between(TIMESTAMP, TIMESTAMP, BOOLEAN);
DROP FUNCTION IF EXISTS public.bodyguard_billable_hours(public.bodyguards, TIMESTAMP, TIMESTAMP);

-- Internal helper; only the search functions call it.
REVOKE ALL ON FUNCTION public.bodyguard_covers(public.bodyguards, TIMESTAMP, TIMESTAMP) FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';
