-- ==============================================================================
-- MIGRATION: Handle excludeExpiredDocuments inside bodyguards_available_for_slots
--
-- PostgREST cannot filter on computed columns (such as
-- `has_expired_documents(public.bodyguards)`) when querying an RPC `SETOF`
-- result (`column bodyguards.has_expired_documents does not exist`).
-- Moving the check into `p_exclude_expired_documents` avoids the PostgREST
-- computed-column filter on RPCs.
-- ==============================================================================

DROP FUNCTION IF EXISTS public.bodyguards_available_for_slots(JSONB);

CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(
  p_slots JSONB,
  p_exclude_expired_documents BOOLEAN DEFAULT false
)
RETURNS SETOF public.bodyguards
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE (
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
      AS s(date DATE, start_time TIME, end_time TIME)
    WHERE
      -- (D2) Weekly schedule must cover the entire slot.
      NOT EXISTS (
        SELECT 1
        FROM public.listing_availabilities(g) a
        WHERE lower(trim(a.day_of_week)) = lower(trim(to_char(s.date, 'Day')))
          AND public.slot_covers_range(
            a.is_available,
            a.from_time,
            a.to_time,
            s.start_time,
            s.end_time
          )
      )
      -- Must have no CONFIRMED booking overlapping the slot.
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

COMMENT ON FUNCTION public.bodyguards_available_for_slots(JSONB, BOOLEAN) IS
  'Returns bodyguards whose weekly schedule covers every slot in p_slots, who have no overlapping CONFIRMED booking, and optionally have no expired documents.';

REVOKE ALL ON FUNCTION public.bodyguards_available_for_slots(JSONB, BOOLEAN) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.bodyguards_available_for_slots(JSONB, BOOLEAN) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
