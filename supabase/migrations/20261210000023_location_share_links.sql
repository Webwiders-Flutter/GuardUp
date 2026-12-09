-- ==============================================================================
-- MIGRATION: Share-location links for company guards
--
-- A company guard has no account, so the company sends them a link:
--   https://<web host>/share-location/<token>
-- The page (guardup_admin) uses the browser's location and pushes it into the
-- guard's booking_location_shares rows. The token is the only credential.
--
--   booking_location_share_tokens  token hash per share row (no grants: only
--                                  the functions below read it)
--   create_location_share_link()   company: new link for one guard of a booking
--                                  (replaces the previous link)
--   location_share_info()          browser: state of a link (anon)
--   push_location_by_token()       browser: writes the position (anon)
--
-- A link only works while its share row is 'approved', unexpired and the
-- booking is CONFIRMED. Leaving 'approved' deletes the token, so a later
-- re-approval does not revive an old link.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.booking_location_share_tokens (
  share_id UUID PRIMARY KEY
    REFERENCES public.booking_location_shares(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.booking_location_share_tokens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.booking_location_share_tokens FROM public, anon, authenticated;
GRANT ALL ON public.booking_location_share_tokens TO service_role;

COMMENT ON TABLE public.booking_location_share_tokens IS
  'SHA-256 of the share-location link token of a booking_location_shares row. Read only by the link functions.';

-- Token dies with the approval.
CREATE OR REPLACE FUNCTION public.revoke_location_share_token()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.booking_location_share_tokens WHERE share_id = NEW.id;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.revoke_location_share_token() FROM public, anon, authenticated;

DROP TRIGGER IF EXISTS trg_booking_location_shares_revoke_token ON public.booking_location_shares;
CREATE TRIGGER trg_booking_location_shares_revoke_token
AFTER UPDATE OF status ON public.booking_location_shares
FOR EACH ROW
WHEN (NEW.status <> 'approved')
EXECUTE FUNCTION public.revoke_location_share_token();

-- Company: new link for one guard ------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_location_share_link(
  p_booking_id UUID,
  p_bodyguard_id UUID
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings;
  v_share public.booking_location_shares;
  v_token TEXT;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
  IF NOT FOUND OR v_booking.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'Booking not found.' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.companies c
    JOIN public.bodyguards g ON g.company_id = c.id
    WHERE c.user_id = auth.uid()
      AND g.id = p_bodyguard_id
      AND g.user_id IS NULL
      AND g.id = ANY(v_booking.bodyguard_ids)
  ) THEN
    RAISE EXCEPTION 'Not allowed.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_share
  FROM public.booking_location_shares
  WHERE booking_id = p_booking_id AND bodyguard_id = p_bodyguard_id;

  IF NOT FOUND OR v_share.status <> 'approved' OR v_share.expires_at <= NOW() THEN
    RAISE EXCEPTION 'Location sharing is not approved for this guard.' USING ERRCODE = '55000';
  END IF;

  v_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');

  INSERT INTO public.booking_location_share_tokens (share_id, token_hash)
  VALUES (v_share.id, encode(sha256(convert_to(v_token, 'UTF8')), 'hex'))
  ON CONFLICT (share_id) DO UPDATE
    SET token_hash = EXCLUDED.token_hash, created_at = NOW();

  RETURN v_token;
END;
$$;

-- Browser: what does this link say? -----------------------------------------------
-- state: 'active' | 'ended' (expired, paused, cancelled) | 'invalid'
CREATE OR REPLACE FUNCTION public.location_share_info(p_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row RECORD;
BEGIN
  SELECT s.status, s.expires_at, b.status AS booking_status, b.booking_number,
         g.name AS guard_name, c.company_name
  INTO v_row
  FROM public.booking_location_share_tokens t
  JOIN public.booking_location_shares s ON s.id = t.share_id
  JOIN public.bookings b ON b.id = s.booking_id
  JOIN public.bodyguards g ON g.id = s.bodyguard_id
  LEFT JOIN public.companies c ON c.id = g.company_id
  WHERE t.token_hash = encode(sha256(convert_to(COALESCE(p_token, ''), 'UTF8')), 'hex');

  IF NOT FOUND THEN
    RETURN jsonb_build_object('state', 'invalid');
  END IF;

  IF v_row.status <> 'approved' OR v_row.expires_at <= NOW()
     OR v_row.booking_status <> 'CONFIRMED' THEN
    RETURN jsonb_build_object('state', 'ended');
  END IF;

  RETURN jsonb_build_object(
    'state', 'active',
    'booking_number', v_row.booking_number,
    'guard_name', v_row.guard_name,
    'company_name', v_row.company_name,
    'expires_at', v_row.expires_at
  );
END;
$$;

-- Browser: write the position ------------------------------------------------------
-- Updates every approved, unexpired row of the link's guard (like
-- push_my_location). Returns how many rows are being shared: 0 = stop. Rows
-- written less than 2 s ago are skipped but still counted.
CREATE OR REPLACE FUNCTION public.push_location_by_token(
  p_token TEXT,
  p_lat DOUBLE PRECISION,
  p_lng DOUBLE PRECISION,
  p_accuracy DOUBLE PRECISION DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_share public.booking_location_shares;
  v_active INTEGER;
BEGIN
  IF p_lat IS NULL OR p_lng IS NULL
     OR p_lat NOT BETWEEN -90 AND 90 OR p_lng NOT BETWEEN -180 AND 180 THEN
    RAISE EXCEPTION 'Invalid position.' USING ERRCODE = '22023';
  END IF;

  SELECT s.* INTO v_share
  FROM public.booking_location_share_tokens t
  JOIN public.booking_location_shares s ON s.id = t.share_id
  WHERE t.token_hash = encode(sha256(convert_to(COALESCE(p_token, ''), 'UTF8')), 'hex')
    AND s.status = 'approved'
    AND s.expires_at > NOW();

  IF NOT FOUND THEN
    RETURN 0;
  END IF;

  SELECT COUNT(*) INTO v_active
  FROM public.booking_location_shares s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE s.bodyguard_id = v_share.bodyguard_id
    AND s.status = 'approved'
    AND s.expires_at > NOW()
    AND b.status = 'CONFIRMED';

  UPDATE public.booking_location_shares s
  SET lat = p_lat,
      lng = p_lng,
      accuracy = p_accuracy,
      position_updated_at = NOW()
  FROM public.bookings b
  WHERE b.id = s.booking_id
    AND s.bodyguard_id = v_share.bodyguard_id
    AND s.status = 'approved'
    AND s.expires_at > NOW()
    AND b.status = 'CONFIRMED'
    AND (s.position_updated_at IS NULL
         OR s.position_updated_at < NOW() - INTERVAL '2 seconds');

  RETURN v_active;
END;
$$;

REVOKE ALL ON FUNCTION public.create_location_share_link(UUID, UUID) FROM public, anon;
REVOKE ALL ON FUNCTION public.location_share_info(TEXT) FROM public;
REVOKE ALL ON FUNCTION public.push_location_by_token(TEXT, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) FROM public;
GRANT EXECUTE ON FUNCTION public.create_location_share_link(UUID, UUID) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.location_share_info(TEXT) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.push_location_by_token(TEXT, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) TO anon, authenticated, service_role;

NOTIFY pgrst, 'reload schema';
