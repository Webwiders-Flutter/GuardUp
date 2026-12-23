-- ==============================================================================
-- MIGRATION: View link of a booking's live location, for family and friends
--
-- Once the guard approved location sharing, the customer can send a link:
--   https://<web host>/track/<token>
-- Anyone with it sees the guards on a map, without an account, until the
-- booking ends or the customer stops the link. It only reads: the link a
-- company sends its guard (booking_location_share_tokens) is a different one,
-- because that token can write positions.
--
--   bookings.location_view_token   one link per booking; NULL = no link
--   create_location_view_link()    customer: the booking's link (the same one
--                                  until it is stopped)
--   stop_location_view_link()      customer: the link stops working
--   location_view_info()           browser: what the link shows (anon)
--
-- Full write-up: documentation/bookings.md
-- ==============================================================================

ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS location_view_token TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_bookings_location_view_token
  ON public.bookings (location_view_token)
  WHERE location_view_token IS NOT NULL;

COMMENT ON COLUMN public.bookings.location_view_token IS
  'Secret of the customer''s live-location view link; NULL when there is none. Written only by create_location_view_link() and stop_location_view_link().';

-- The parties may update their booking row, so without this a client could set
-- an easily guessed token. Not SECURITY DEFINER on purpose: inside the two
-- functions below current_user is their owner, for a client it is its own role.
CREATE OR REPLACE FUNCTION public.protect_location_view_token()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user IN ('anon', 'authenticated')
     AND NEW.location_view_token IS DISTINCT FROM
         (CASE WHEN TG_OP = 'UPDATE' THEN OLD.location_view_token END) THEN
    RAISE EXCEPTION 'The location link cannot be set directly.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_location_view_token() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_bookings_protect_location_view_token ON public.bookings;
CREATE TRIGGER trg_bookings_protect_location_view_token
BEFORE INSERT OR UPDATE OF location_view_token ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.protect_location_view_token();

-- Customer: the booking's link -------------------------------------------------
-- Returns the token. Sharing again returns the same one, so a link that was
-- already sent keeps working.
CREATE OR REPLACE FUNCTION public.create_location_view_link(p_booking_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings;
  v_token TEXT;
BEGIN
  -- Locked, so two taps cannot create two tokens.
  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id AND customer_id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.' USING ERRCODE = '42501';
  END IF;
  IF v_booking.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'Only a confirmed booking can share its location.' USING ERRCODE = '55000';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.booking_location_shares s
    WHERE s.booking_id = p_booking_id AND s.status = 'approved' AND s.expires_at > NOW()
  ) THEN
    RAISE EXCEPTION 'Location sharing is not approved for this booking.' USING ERRCODE = '55000';
  END IF;

  IF v_booking.location_view_token IS NOT NULL THEN
    RETURN v_booking.location_view_token;
  END IF;

  v_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  UPDATE public.bookings SET location_view_token = v_token WHERE id = p_booking_id;
  RETURN v_token;
END;
$$;

-- Customer: the link stops working at once. Sharing again makes a new link.
CREATE OR REPLACE FUNCTION public.stop_location_view_link(p_booking_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.bookings
  SET location_view_token = NULL
  WHERE id = p_booking_id AND customer_id = auth.uid();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.' USING ERRCODE = '42501';
  END IF;
END;
$$;

-- Browser: what the link shows -------------------------------------------------
-- state: 'active'  | someone is sharing. guards: name, lat, lng, updated_at;
--                    lat and lng are null until the first position arrives
--        'paused'  | nobody is sharing now, but the booking is still on
--        'ended'   | the booking is over or was cancelled
--        'invalid' | unknown or stopped link
-- Nothing else about the booking, the customer or the guards is returned.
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

REVOKE ALL ON FUNCTION public.create_location_view_link(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.stop_location_view_link(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.location_view_info(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_location_view_link(UUID) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.stop_location_view_link(UUID) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.location_view_info(TEXT) TO anon, authenticated, service_role;

NOTIFY pgrst, 'reload schema';
