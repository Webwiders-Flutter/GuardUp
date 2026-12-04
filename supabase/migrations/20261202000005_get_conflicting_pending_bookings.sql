-- ==============================================================================
-- MIGRATION: RPC to list PENDING bookings that conflict with a given booking
--
-- Used before accepting a booking so the guard/company sees which pending
-- bookings share at least one guard and one overlapping slot and will be
-- automatically rejected upon confirmation (trg_bookings_confirmed_conflicts).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.get_conflicting_pending_bookings(
  p_booking_id UUID
)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT DISTINCT ob.*
  FROM public.bookings ob
  WHERE ob.id <> p_booking_id
    AND ob.status = 'PENDING'::public.booking_status
    AND EXISTS (
      SELECT 1
      FROM public.booking_slots ns
      JOIN public.booking_slots os ON os.bodyguard_id = ns.bodyguard_id
      WHERE ns.booking_id = p_booking_id
        AND os.booking_id = ob.id
        AND ns.bodyguard_id IS NOT NULL
        AND os.start_date <= ns.end_date
        AND os.end_date >= ns.start_date
        AND os.start_time < ns.end_time
        AND os.end_time > ns.start_time
    )
  ORDER BY ob.created_at DESC;
$$;

COMMENT ON FUNCTION public.get_conflicting_pending_bookings(UUID) IS
  'Returns PENDING bookings that share at least one bodyguard and one overlapping slot with p_booking_id.';

REVOKE ALL ON FUNCTION public.get_conflicting_pending_bookings(UUID) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_conflicting_pending_bookings(UUID) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
