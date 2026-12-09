-- ==============================================================================
-- MIGRATION: booking_location_shares
--
-- Live location sharing lives in one table, one row per booking + guard:
-- request status, rejection reason, the guard's latest position and an expiry
-- (end of the booking's last slot). It replaces:
--   - bookings.shared_location_status / share_location_reason (+ trigger),
--   - bodyguards.current_lat / current_lng / last_location_updated_at,
--   - the bookings notification trigger of 20261210000020 (notifications are
--     now sent by the functions below, once per request instead of per row),
--   - my_sharing_booking_ids() / stop_my_location_sharing() (rewritten).
--
-- Rules
--   - Nobody writes the table directly; every change goes through a function.
--   - A row is read-only once expires_at has passed (trigger).
--   - A position is kept only while status = 'approved'; any other status
--     clears it. Approving clears the reason; the reason otherwise stays until
--     the next approval.
-- ==============================================================================

-- 1. Table ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.booking_location_shares (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  bodyguard_id UUID NOT NULL REFERENCES public.bodyguards(id) ON DELETE CASCADE,
  status public.shared_location_status NOT NULL DEFAULT 'paused',
  reason TEXT,
  lat DOUBLE PRECISION,
  lng DOUBLE PRECISION,
  accuracy DOUBLE PRECISION,
  position_updated_at TIMESTAMPTZ,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (booking_id, bodyguard_id)
);

CREATE INDEX IF NOT EXISTS idx_booking_location_shares_bodyguard_active
  ON public.booking_location_shares (bodyguard_id, expires_at)
  WHERE status = 'approved';

COMMENT ON TABLE public.booking_location_shares IS
  'Live location sharing per booking and guard: request status, latest position, expiry. Written only through functions.';
COMMENT ON COLUMN public.booking_location_shares.expires_at IS
  'End of the booking''s last slot (booking timezone). The row is read-only afterwards.';

DROP TRIGGER IF EXISTS set_booking_location_shares_updated_at ON public.booking_location_shares;
CREATE TRIGGER set_booking_location_shares_updated_at
BEFORE UPDATE ON public.booking_location_shares
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 2. Row rules -----------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_booking_location_share_rules()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.expires_at <= NOW() THEN
    RAISE EXCEPTION 'This location share has expired and can no longer change.'
      USING ERRCODE = '55000';
  END IF;

  IF NEW.status = 'approved' THEN
    NEW.reason := NULL;
  ELSE
    NEW.lat := NULL;
    NEW.lng := NULL;
    NEW.accuracy := NULL;
    NEW.position_updated_at := NULL;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_booking_location_shares_rules ON public.booking_location_shares;
CREATE TRIGGER trg_booking_location_shares_rules
BEFORE INSERT OR UPDATE ON public.booking_location_shares
FOR EACH ROW
EXECUTE FUNCTION public.enforce_booking_location_share_rules();

-- 3. Helpers (internal) --------------------------------------------------------
CREATE OR REPLACE FUNCTION public.booking_location_expiry(p_booking_id UUID)
RETURNS TIMESTAMPTZ
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT MAX((s.end_date + s.end_time) AT TIME ZONE b.timezone)
  FROM public.booking_slots s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE s.booking_id = p_booking_id;
$$;

CREATE OR REPLACE FUNCTION public.booking_provider_user_ids(p_booking public.bookings)
RETURNS UUID[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(ARRAY_AGG(DISTINCT x.user_id), '{}')
  FROM (
    SELECT c.user_id
    FROM public.companies c
    JOIN public.users u ON u.id = c.user_id
    WHERE c.id = p_booking.company_id AND u.status <> 'DELETED'
    UNION ALL
    SELECT b.user_id
    FROM public.bodyguards b
    JOIN public.users u ON u.id = b.user_id
    WHERE p_booking.company_id IS NULL
      AND b.id = ANY(p_booking.bodyguard_ids)
      AND u.status <> 'DELETED'
  ) x
  WHERE x.user_id IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.booking_location_expiry(UUID) FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION public.booking_provider_user_ids(public.bookings) FROM public, anon, authenticated;

-- 4. Backfill from the old columns, then drop them -----------------------------
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'bookings'
      AND column_name = 'shared_location_status'
  ) THEN
    INSERT INTO public.booking_location_shares
      (booking_id, bodyguard_id, status, reason, expires_at)
    SELECT b.id, g.id, b.shared_location_status, b.share_location_reason,
           public.booking_location_expiry(b.id)
    FROM public.bookings b
    JOIN public.bodyguards g ON g.id = ANY(b.bodyguard_ids)
    WHERE b.shared_location_status <> 'paused'
      AND public.booking_location_expiry(b.id) IS NOT NULL
    ON CONFLICT (booking_id, bodyguard_id) DO NOTHING;
  END IF;
END $$;

DROP TRIGGER IF EXISTS trg_bookings_clear_share_location_reason ON public.bookings;
DROP FUNCTION IF EXISTS public.clear_share_location_reason_on_approve();
DROP TRIGGER IF EXISTS trg_bookings_location_notifications ON public.bookings;
DROP FUNCTION IF EXISTS public.handle_booking_location_notifications();

ALTER TABLE public.bookings
  DROP COLUMN IF EXISTS shared_location_status,
  DROP COLUMN IF EXISTS share_location_reason;

ALTER TABLE public.bodyguards
  DROP COLUMN IF EXISTS current_lat,
  DROP COLUMN IF EXISTS current_lng,
  DROP COLUMN IF EXISTS last_location_updated_at;

-- 5. Read access (writes only through functions) --------------------------------
ALTER TABLE public.booking_location_shares ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Booking participants can view location shares" ON public.booking_location_shares;
CREATE POLICY "Booking participants can view location shares"
  ON public.booking_location_shares
  FOR SELECT
  TO authenticated
  USING (
    -- bookings RLS already limits this to the customer, the guards, the
    -- company and admins.
    EXISTS (SELECT 1 FROM public.bookings b WHERE b.id = booking_location_shares.booking_id)
  );

REVOKE ALL ON public.booking_location_shares FROM public, anon, authenticated;
GRANT SELECT ON public.booking_location_shares TO authenticated;
GRANT ALL ON public.booking_location_shares TO service_role;

-- 6. Customer: request ---------------------------------------------------------
-- Creates or resets a 'pending' row for every guard of the booking. Rows that
-- are already pending or approved stay as they are. Returns the rows now
-- pending because of this call.
CREATE OR REPLACE FUNCTION public.request_location_share(p_booking_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings;
  v_expires TIMESTAMPTZ;
  v_count INTEGER;
  v_customer_name TEXT;
  v_recipient UUID;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Booking not found.' USING ERRCODE = '42501';
  END IF;
  IF v_booking.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'Only a confirmed booking can share its location.' USING ERRCODE = '55000';
  END IF;

  v_expires := public.booking_location_expiry(p_booking_id);
  IF v_expires IS NULL OR v_expires <= NOW() THEN
    RAISE EXCEPTION 'This booking has ended.' USING ERRCODE = '55000';
  END IF;

  INSERT INTO public.booking_location_shares AS s
    (booking_id, bodyguard_id, status, expires_at)
  SELECT p_booking_id, g.id, 'pending'::public.shared_location_status, v_expires
  FROM public.bodyguards g
  WHERE g.id = ANY(v_booking.bodyguard_ids)
  ON CONFLICT (booking_id, bodyguard_id) DO UPDATE
    SET status = 'pending'
    WHERE s.status IN ('paused', 'rejected');
  GET DIAGNOSTICS v_count = ROW_COUNT;

  IF v_count > 0 THEN
    SELECT COALESCE(NULLIF(btrim(u.name), ''), 'Customer')
    INTO v_customer_name
    FROM public.users u WHERE u.id = v_booking.customer_id;

    FOREACH v_recipient IN ARRAY public.booking_provider_user_ids(v_booking) LOOP
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (
        v_recipient,
        'BOOKING_LOCATION_REQUESTED'::public.notification_type,
        'Live location requested',
        COALESCE(v_customer_name, 'Customer')
          || ' wants to track your live location for booking '
          || v_booking.booking_number || '.',
        jsonb_build_object(
          'event', 'BOOKING_LOCATION_REQUESTED',
          'booking_id', v_booking.id,
          'booking_number', v_booking.booking_number,
          'route', '/booking-detail/' || v_booking.id::text
        )
      );
    END LOOP;
  END IF;

  RETURN v_count;
END;
$$;

-- 7. Provider: approve / reject / pause ------------------------------------------
-- A company acts on every row of the booking; a guard on their own row.
--   approved: from pending       rejected: from pending (reason required)
--   paused:   from approved
-- Returns the rows changed; raises when none match.
CREATE OR REPLACE FUNCTION public.respond_location_share(
  p_booking_id UUID,
  p_status public.shared_location_status,
  p_reason TEXT DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings;
  v_is_company BOOLEAN;
  v_own_guard_ids UUID[];
  v_reason TEXT := NULLIF(btrim(COALESCE(p_reason, '')), '');
  v_from public.shared_location_status[];
  v_count INTEGER;
BEGIN
  IF p_status NOT IN ('approved', 'rejected', 'paused') THEN
    RAISE EXCEPTION 'Invalid status.' USING ERRCODE = '22023';
  END IF;
  IF p_status = 'rejected' AND v_reason IS NULL THEN
    RAISE EXCEPTION 'A reason is required to reject.' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.' USING ERRCODE = '42501';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.companies c
    WHERE c.user_id = auth.uid()
      AND (
        c.id = v_booking.company_id
        OR EXISTS (
          SELECT 1 FROM public.bodyguards g
          WHERE g.company_id = c.id AND g.id = ANY(v_booking.bodyguard_ids)
        )
      )
  ) INTO v_is_company;

  SELECT COALESCE(ARRAY_AGG(g.id), '{}') INTO v_own_guard_ids
  FROM public.bodyguards g
  WHERE g.user_id = auth.uid() AND g.id = ANY(v_booking.bodyguard_ids);

  IF NOT v_is_company AND cardinality(v_own_guard_ids) = 0 THEN
    RAISE EXCEPTION 'Not allowed.' USING ERRCODE = '42501';
  END IF;

  v_from := CASE p_status
    WHEN 'paused' THEN ARRAY['approved']::public.shared_location_status[]
    ELSE ARRAY['pending']::public.shared_location_status[]
  END;

  UPDATE public.booking_location_shares s
  SET status = p_status,
      reason = CASE WHEN p_status = 'rejected' THEN v_reason ELSE s.reason END
  WHERE s.booking_id = p_booking_id
    AND s.status = ANY(v_from)
    AND s.expires_at > NOW()
    AND (v_is_company OR s.bodyguard_id = ANY(v_own_guard_ids));
  GET DIAGNOSTICS v_count = ROW_COUNT;

  IF v_count = 0 THEN
    RAISE EXCEPTION 'There is no open location request to change.' USING ERRCODE = '55000';
  END IF;

  IF p_status IN ('approved', 'rejected') THEN
    INSERT INTO public.notifications (user_id, type, title, body, data)
    SELECT
      v_booking.customer_id,
      CASE p_status WHEN 'approved'
        THEN 'BOOKING_LOCATION_APPROVED'::public.notification_type
        ELSE 'BOOKING_LOCATION_REJECTED'::public.notification_type END,
      CASE p_status WHEN 'approved'
        THEN 'Location request approved' ELSE 'Location request rejected' END,
      CASE p_status
        WHEN 'approved' THEN
          'You can now track the live location for booking '
            || v_booking.booking_number || '.'
        ELSE
          'Your location request for booking ' || v_booking.booking_number
            || ' was rejected: ' || v_reason
      END,
      jsonb_build_object(
        'event', 'BOOKING_LOCATION_' || upper(p_status::text),
        'booking_id', v_booking.id,
        'booking_number', v_booking.booking_number,
        'route', '/booking-detail/' || v_booking.id::text
      )
    FROM public.users u
    WHERE u.id = v_booking.customer_id AND u.status <> 'DELETED';
  END IF;

  RETURN v_count;
END;
$$;

-- 8. Guard: position, resume, stop ------------------------------------------------
-- Writes the position into every unexpired, approved row of the signed-in
-- guard (confirmed bookings only). Returns the rows updated: 0 means nothing is
-- being shared any more and the app can stop tracking.
CREATE OR REPLACE FUNCTION public.push_my_location(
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
  v_count INTEGER;
BEGIN
  UPDATE public.booking_location_shares s
  SET lat = p_lat,
      lng = p_lng,
      accuracy = p_accuracy,
      position_updated_at = NOW()
  FROM public.bodyguards g, public.bookings b
  WHERE g.id = s.bodyguard_id
    AND g.user_id = auth.uid()
    AND b.id = s.booking_id
    AND b.status = 'CONFIRMED'
    AND s.status = 'approved'
    AND s.expires_at > NOW();
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

-- Bookings the signed-in guard is currently sharing (approved, unexpired).
CREATE OR REPLACE FUNCTION public.my_sharing_booking_ids()
RETURNS SETOF UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT s.booking_id
  FROM public.booking_location_shares s
  JOIN public.bodyguards g ON g.id = s.bodyguard_id
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE g.user_id = auth.uid()
    AND b.status = 'CONFIRMED'
    AND s.status = 'approved'
    AND s.expires_at > NOW();
$$;

-- Pauses every unexpired approved row of the signed-in guard. Returns how many.
CREATE OR REPLACE FUNCTION public.stop_my_location_sharing()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count INTEGER;
BEGIN
  UPDATE public.booking_location_shares s
  SET status = 'paused'
  FROM public.bodyguards g
  WHERE g.id = s.bodyguard_id
    AND g.user_id = auth.uid()
    AND s.status = 'approved'
    AND s.expires_at > NOW();
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

-- 9. Grants ----------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.request_location_share(UUID) FROM public, anon;
REVOKE ALL ON FUNCTION public.respond_location_share(UUID, public.shared_location_status, TEXT) FROM public, anon;
REVOKE ALL ON FUNCTION public.push_my_location(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) FROM public, anon;
REVOKE ALL ON FUNCTION public.my_sharing_booking_ids() FROM public, anon;
REVOKE ALL ON FUNCTION public.stop_my_location_sharing() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.request_location_share(UUID) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.respond_location_share(UUID, public.shared_location_status, TEXT) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.push_my_location(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.my_sharing_booking_ids() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.stop_my_location_sharing() TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
