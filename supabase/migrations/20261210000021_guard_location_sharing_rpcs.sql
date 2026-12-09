-- ==============================================================================
-- MIGRATION: Guard live location sharing RPCs
--
--   my_sharing_booking_ids()    Bookings the signed-in guard is currently
--                               sharing: CONFIRMED, shared_location_status
--                               'approved', not completed. The app resumes
--                               tracking for these after a restart.
--   stop_my_location_sharing()  Pauses sharing on EVERY approved booking the
--                               signed-in guard is on (completed or not) and
--                               clears the guard's stored position. Called when
--                               the guard does not give the location access
--                               sharing needs. Returns the bookings paused.
--
-- Both resolve the guard from auth.uid() (bodyguards.user_id); callers cannot
-- name another guard.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.my_sharing_booking_ids()
RETURNS SETOF UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT b.id
  FROM public.bookings b
  WHERE b.status = 'CONFIRMED'::public.booking_status
    AND b.shared_location_status = 'approved'::public.shared_location_status
    AND NOT public.is_completed(b)
    AND EXISTS (
      SELECT 1
      FROM public.bodyguards g
      WHERE g.user_id = auth.uid()
        AND g.id = ANY(b.bodyguard_ids)
    );
$$;

CREATE OR REPLACE FUNCTION public.stop_my_location_sharing()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_guard_ids UUID[];
  v_count INTEGER := 0;
BEGIN
  SELECT COALESCE(ARRAY_AGG(g.id), '{}')
  INTO v_guard_ids
  FROM public.bodyguards g
  WHERE g.user_id = auth.uid();

  IF cardinality(v_guard_ids) = 0 THEN
    RETURN 0;
  END IF;

  UPDATE public.bookings
  SET shared_location_status = 'paused'
  WHERE shared_location_status = 'approved'
    AND bodyguard_ids && v_guard_ids;
  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE public.bodyguards
  SET current_lat = NULL,
      current_lng = NULL,
      last_location_updated_at = NULL
  WHERE id = ANY(v_guard_ids);

  RETURN v_count;
END;
$$;

COMMENT ON FUNCTION public.my_sharing_booking_ids() IS
  'Ids of the signed-in guard''s confirmed, uncompleted bookings whose location sharing is approved.';
COMMENT ON FUNCTION public.stop_my_location_sharing() IS
  'Pauses location sharing on all approved bookings of the signed-in guard and clears their stored position. Returns how many bookings were paused.';

REVOKE ALL ON FUNCTION public.my_sharing_booking_ids() FROM public, anon;
REVOKE ALL ON FUNCTION public.stop_my_location_sharing() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.my_sharing_booking_ids() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.stop_my_location_sharing() TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
