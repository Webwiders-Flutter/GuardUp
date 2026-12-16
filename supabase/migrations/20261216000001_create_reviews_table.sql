-- ==============================================================================
-- MIGRATION: Create public.reviews + rating / review_count aggregates
--
-- A customer reviews a COMPLETED booking once. The review applies to every
-- bodyguard on that booking (and to the company, if the booking has one), so
-- the guard ids are copied from the booking, never sent by the client.
--
-- 1. review_count on bodyguards and companies (rating already exists)
-- 2. Table + constraints + indexes
-- 3. BEFORE INSERT: validate the booking and copy bodyguard_ids / company_id
-- 4. BEFORE UPDATE: identity columns are frozen
-- 5. AFTER INSERT / UPDATE / DELETE: recompute rating + review_count
-- 6. Clients cannot write rating / review_count
-- 7. AFTER INSERT: notify the guards and the company
-- 8. RLS
-- ==============================================================================

-- 1. Aggregate columns ---------------------------------------------------------
ALTER TABLE public.bodyguards
  ADD COLUMN IF NOT EXISTS review_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.companies
  ADD COLUMN IF NOT EXISTS review_count INTEGER NOT NULL DEFAULT 0;

COMMENT ON COLUMN public.bodyguards.review_count IS
  'Number of reviews received. Maintained by triggers on public.reviews; never written by clients.';
COMMENT ON COLUMN public.companies.review_count IS
  'Number of reviews received. Maintained by triggers on public.reviews; never written by clients.';

-- 2. Table ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  -- Reviewer name / photo at review time (customers cannot read public.users).
  customer_name TEXT NOT NULL DEFAULT 'Customer',
  customer_image_url TEXT NULL,
  -- Copied from the booking on insert (see trigger 3).
  bodyguard_ids UUID[] NOT NULL DEFAULT '{}',
  company_id UUID NULL REFERENCES public.companies(id) ON DELETE SET NULL,
  rating SMALLINT NOT NULL,
  review_text TEXT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- One review per booking.
  CONSTRAINT reviews_booking_id_key UNIQUE (booking_id),
  CONSTRAINT reviews_rating_range CHECK (rating BETWEEN 1 AND 5),
  CONSTRAINT reviews_text_length CHECK (review_text IS NULL OR char_length(review_text) <= 1000)
);

COMMENT ON TABLE public.reviews IS
  'Customer review of a completed booking. Every bodyguard on the booking (and its company) receives the same rating and text.';
COMMENT ON COLUMN public.reviews.customer_name IS
  'Snapshot of users.name when the review was written. Set by the trigger; stays even if the customer renames.';
COMMENT ON COLUMN public.reviews.customer_image_url IS
  'Snapshot of users.profile_image_url when the review was written. Set by the trigger.';
COMMENT ON COLUMN public.reviews.bodyguard_ids IS
  'Snapshot of public.bookings.bodyguard_ids at review time. No FK (array); a deleted bodyguard simply stops matching.';
COMMENT ON COLUMN public.reviews.company_id IS
  'Snapshot of public.bookings.company_id; NULL for independent-guard bookings.';

CREATE INDEX IF NOT EXISTS idx_reviews_bodyguard_ids
  ON public.reviews USING GIN (bodyguard_ids);
CREATE INDEX IF NOT EXISTS idx_reviews_company_id
  ON public.reviews (company_id, created_at DESC)
  WHERE company_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_reviews_customer_id
  ON public.reviews (customer_id);

DROP TRIGGER IF EXISTS set_reviews_updated_at ON public.reviews;
CREATE TRIGGER set_reviews_updated_at
BEFORE UPDATE ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- 3. BEFORE INSERT: validate and copy from the booking -------------------------
-- SECURITY DEFINER so the booking can be read whatever the caller's RLS.
CREATE OR REPLACE FUNCTION public.prepare_review()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_user RECORD;
BEGIN
  SELECT * INTO v_booking FROM public.bookings WHERE id = NEW.booking_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found' USING ERRCODE = 'P0002';
  END IF;
  IF v_booking.customer_id IS DISTINCT FROM NEW.customer_id THEN
    RAISE EXCEPTION 'Only the customer of the booking can review it' USING ERRCODE = '42501';
  END IF;
  -- COMPLETED, or CONFIRMED with every slot already ended (the app shows that
  -- as completed until the hourly job updates the status).
  IF v_booking.status <> 'COMPLETED'::public.booking_status
     AND NOT public.is_completed(v_booking) THEN
    RAISE EXCEPTION 'Only a completed booking can be reviewed' USING ERRCODE = '23514';
  END IF;

  SELECT u.name, u.profile_image_url INTO v_user
  FROM public.users u WHERE u.id = NEW.customer_id;
  NEW.customer_name := COALESCE(NULLIF(btrim(v_user.name), ''), 'Customer');
  NEW.customer_image_url := NULLIF(btrim(v_user.profile_image_url), '');

  NEW.bodyguard_ids := v_booking.bodyguard_ids;
  NEW.company_id := v_booking.company_id;
  NEW.review_text := NULLIF(btrim(NEW.review_text), '');
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_reviews_prepare ON public.reviews;
CREATE TRIGGER trg_reviews_prepare
BEFORE INSERT ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.prepare_review();

-- 4. BEFORE UPDATE: only rating and text can change (admin moderation) ---------
CREATE OR REPLACE FUNCTION public.freeze_review_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.booking_id IS DISTINCT FROM OLD.booking_id
     OR NEW.customer_id IS DISTINCT FROM OLD.customer_id
     OR NEW.customer_name IS DISTINCT FROM OLD.customer_name
     OR NEW.customer_image_url IS DISTINCT FROM OLD.customer_image_url
     OR NEW.bodyguard_ids IS DISTINCT FROM OLD.bodyguard_ids
     OR NEW.company_id IS DISTINCT FROM OLD.company_id THEN
    RAISE EXCEPTION 'The booking and recipients of a review cannot be changed' USING ERRCODE = '42501';
  END IF;
  NEW.review_text := NULLIF(btrim(NEW.review_text), '');
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_reviews_freeze_identity ON public.reviews;
CREATE TRIGGER trg_reviews_freeze_identity
BEFORE UPDATE ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.freeze_review_identity();

-- 5. Aggregates ----------------------------------------------------------------
-- Recomputed from the reviews rather than adjusted incrementally: the result
-- is the same average, and an edit or a delete can never leave it drifting.
-- The profile rows are locked first (in id order, so two reviews cannot
-- deadlock) so that concurrent reviews of the same guard queue up and the
-- later one sees the earlier one.
CREATE OR REPLACE FUNCTION public.refresh_review_aggregates(
  p_bodyguard_ids UUID[],
  p_company_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF COALESCE(array_length(p_bodyguard_ids, 1), 0) > 0 THEN
    PERFORM 1 FROM public.bodyguards
    WHERE id = ANY(p_bodyguard_ids)
    ORDER BY id
    FOR UPDATE;

    UPDATE public.bodyguards b
    SET rating = s.avg_rating,
        review_count = s.cnt
    FROM (
      SELECT g.id,
             COUNT(r.id)::INTEGER AS cnt,
             COALESCE(ROUND(AVG(r.rating), 1), 0.0)::NUMERIC(2, 1) AS avg_rating
      FROM public.bodyguards g
      LEFT JOIN public.reviews r ON r.bodyguard_ids @> ARRAY[g.id]
      WHERE g.id = ANY(p_bodyguard_ids)
      GROUP BY g.id
    ) s
    WHERE b.id = s.id
      AND (b.rating IS DISTINCT FROM s.avg_rating OR b.review_count IS DISTINCT FROM s.cnt);
  END IF;

  IF p_company_id IS NOT NULL THEN
    PERFORM 1 FROM public.companies WHERE id = p_company_id FOR UPDATE;

    UPDATE public.companies c
    SET rating = s.avg_rating,
        review_count = s.cnt
    FROM (
      SELECT COUNT(*)::INTEGER AS cnt,
             COALESCE(ROUND(AVG(r.rating), 1), 0.0)::DOUBLE PRECISION AS avg_rating
      FROM public.reviews r
      WHERE r.company_id = p_company_id
    ) s
    WHERE c.id = p_company_id
      AND (c.rating IS DISTINCT FROM s.avg_rating OR c.review_count IS DISTINCT FROM s.cnt);
  END IF;
END;
$$;

-- Internal helper: not callable through the API.
REVOKE ALL ON FUNCTION public.refresh_review_aggregates(UUID[], UUID) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.handle_review_aggregates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM public.refresh_review_aggregates(OLD.bodyguard_ids, OLD.company_id);
    RETURN OLD;
  END IF;

  -- INSERT and UPDATE (identity is frozen, so the recipients are the same).
  PERFORM public.refresh_review_aggregates(NEW.bodyguard_ids, NEW.company_id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_reviews_aggregates ON public.reviews;
CREATE TRIGGER trg_reviews_aggregates
AFTER INSERT OR UPDATE OF rating OR DELETE ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.handle_review_aggregates();

-- Clients cannot write the aggregates. Same pattern as guard_profile_ownership():
-- only direct client writes are blocked; triggers, SECURITY DEFINER functions
-- and admins are not. Covers companies.rating too, which was unprotected.
-- Deliberately NOT security definer: current_user must be the caller's role.
CREATE OR REPLACE FUNCTION public.guard_review_aggregates()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR COALESCE(public.is_admin(), false) THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.rating := 0;
    NEW.review_count := 0;
  ELSIF NEW.rating IS DISTINCT FROM OLD.rating
        OR NEW.review_count IS DISTINCT FROM OLD.review_count THEN
    RAISE EXCEPTION 'Rating and review count come from reviews and cannot be changed' USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bodyguards_guard_review_aggregates ON public.bodyguards;
CREATE TRIGGER trg_bodyguards_guard_review_aggregates
BEFORE INSERT OR UPDATE ON public.bodyguards
FOR EACH ROW EXECUTE FUNCTION public.guard_review_aggregates();

DROP TRIGGER IF EXISTS trg_companies_guard_review_aggregates ON public.companies;
CREATE TRIGGER trg_companies_guard_review_aggregates
BEFORE INSERT OR UPDATE ON public.companies
FOR EACH ROW EXECUTE FUNCTION public.guard_review_aggregates();

-- 7. Notify the guards and the company -------------------------------------------
-- Recipients: every bodyguard on the booking who has a login (company-managed
-- guards have none) and the owner of the company. Never blocks the review.
CREATE OR REPLACE FUNCTION public.notify_review_received()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking_no TEXT;
  v_recipient UUID;
BEGIN
  BEGIN
    SELECT COALESCE(NULLIF(btrim(b.booking_number), ''), b.id::text)
    INTO v_booking_no
    FROM public.bookings b
    WHERE b.id = NEW.booking_id;

    FOR v_recipient IN
      SELECT g.user_id FROM public.bodyguards g
      WHERE g.id = ANY(NEW.bodyguard_ids) AND g.user_id IS NOT NULL
      UNION
      SELECT c.user_id FROM public.companies c
      WHERE c.id = NEW.company_id AND c.user_id IS NOT NULL
    LOOP
      INSERT INTO public.notifications (user_id, type, title, body, data)
      VALUES (
        v_recipient,
        'REVIEW'::public.notification_type,
        'New review received',
        NEW.customer_name || ' rated booking ' || COALESCE(v_booking_no, '')
          || ' ' || NEW.rating || '/5.',
        jsonb_build_object(
          'event', 'REVIEW_RECEIVED',
          'review_id', NEW.id,
          'booking_id', NEW.booking_id,
          'rating', NEW.rating
        )
      );
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Review notification failed for review %: %', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_review_received() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_reviews_notify ON public.reviews;
CREATE TRIGGER trg_reviews_notify
AFTER INSERT ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.notify_review_received();

-- 8. Row Level Security --------------------------------------------------------
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.reviews TO authenticated, service_role;

DROP POLICY IF EXISTS "Authenticated users can read reviews" ON public.reviews;
CREATE POLICY "Authenticated users can read reviews"
  ON public.reviews
  FOR SELECT
  TO authenticated
  USING (true);

-- bodyguard_ids / company_id / customer_name / customer_image_url are overwritten
-- by the trigger, and the trigger also checks the booking is the caller's and COMPLETED.
DROP POLICY IF EXISTS "Customers can review their own bookings" ON public.reviews;
CREATE POLICY "Customers can review their own bookings"
  ON public.reviews
  FOR INSERT
  TO authenticated
  WITH CHECK (customer_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Admins have full access to reviews" ON public.reviews;
CREATE POLICY "Admins have full access to reviews"
  ON public.reviews
  FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

NOTIFY pgrst, 'reload schema';
