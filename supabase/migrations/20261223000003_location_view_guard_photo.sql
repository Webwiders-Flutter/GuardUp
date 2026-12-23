-- ==============================================================================
-- MIGRATION: Guard photo on the family tracking link
--
-- location_view_info() also returns each sharing guard's profile photo
-- (photo_url, null without one), for the marker on the map. Everything else is
-- unchanged; the function keeps its grants.
--
-- Full write-up: documentation/bookings.md
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.location_view_info(p_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking_id UUID;
  v_status public.booking_status;
  v_expires TIMESTAMPTZ;
  v_guards JSONB;
BEGIN
  SELECT b.id, b.status INTO v_booking_id, v_status
  FROM public.bookings b
  WHERE b.location_view_token = p_token;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('state', 'invalid');
  END IF;

  SELECT max(s.expires_at),
         jsonb_agg(
           jsonb_build_object(
             'name', g.name,
             'photo_url', g.profile_image_url,
             'lat', s.lat,
             'lng', s.lng,
             'updated_at', s.position_updated_at
           ) ORDER BY g.name, g.id
         ) FILTER (WHERE s.status = 'approved' AND s.expires_at > NOW())
  INTO v_expires, v_guards
  FROM public.booking_location_shares s
  JOIN public.bodyguards g ON g.id = s.bodyguard_id
  WHERE s.booking_id = v_booking_id;

  IF v_status <> 'CONFIRMED' OR v_expires IS NULL OR v_expires <= NOW() THEN
    RETURN jsonb_build_object('state', 'ended');
  END IF;

  RETURN jsonb_build_object(
    'state', CASE WHEN v_guards IS NULL THEN 'paused' ELSE 'active' END,
    'guards', COALESCE(v_guards, '[]'::jsonb)
  );
END;
$$;

NOTIFY pgrst, 'reload schema';
