-- ==============================================================================
-- MIGRATION: Create public.bookings and public.booking_slots tables
--
-- Supports single-guard and multi-guard bookings (optionally via a company)
-- with multiple scheduled date/time slots per booking, per-guard hourly rates,
-- optional applied offer, and tax/commission totals.
-- ==============================================================================

-- 1. Enum ----------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.booking_status AS ENUM (
    'PENDING',
    'CONFIRMED',
    'ON_GOING',
    'COMPLETED',
    'CANCELLED'
  );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- 2. Tables --------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_number TEXT NOT NULL UNIQUE
    DEFAULT ('BK-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),

  -- Parties & Offer
  customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  bodyguard_ids UUID[] NOT NULL,
  company_id UUID NULL REFERENCES public.companies(id) ON DELETE SET NULL,
  applied_offer_id UUID NULL,

  -- Lifecycle
  status public.booking_status NOT NULL DEFAULT 'PENDING'::public.booking_status,

  -- Duration & Pricing
  calculated_duration NUMERIC(10, 2) NOT NULL,
  hourly_rates NUMERIC(10, 2)[] NOT NULL,
  subtotal_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
  discount_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
  tax_percent NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
  tax_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
  platform_commission NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
  platform_commission_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
  total_amount NUMERIC(12, 2) NOT NULL,

  -- Location & Notes
  address TEXT NULL,
  latitude NUMERIC(10, 7) NULL,
  longitude NUMERIC(10, 7) NULL,
  special_instructions TEXT NULL,

  -- Cancellation metadata
  cancellation_reason TEXT NULL,
  cancelled_by UUID NULL REFERENCES public.users(id) ON DELETE SET NULL,
  cancelled_at TIMESTAMPTZ NULL,

  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Constraints
  CONSTRAINT bookings_bodyguard_ids_non_empty
    CHECK (COALESCE(array_length(bodyguard_ids, 1), 0) >= 1),
  CONSTRAINT bookings_hourly_rates_match_bodyguards
    CHECK (array_length(hourly_rates, 1) = array_length(bodyguard_ids, 1)),
  CONSTRAINT bookings_calculated_duration_positive
    CHECK (calculated_duration > 0),
  CONSTRAINT bookings_subtotal_non_negative
    CHECK (subtotal_amount >= 0),
  CONSTRAINT bookings_discount_non_negative
    CHECK (discount_amount >= 0),
  CONSTRAINT bookings_tax_percent_range
    CHECK (tax_percent >= 0 AND tax_percent <= 100),
  CONSTRAINT bookings_tax_amount_non_negative
    CHECK (tax_amount >= 0),
  CONSTRAINT bookings_platform_commission_non_negative
    CHECK (platform_commission >= 0),
  CONSTRAINT bookings_platform_commission_amount_non_negative
    CHECK (platform_commission_amount >= 0),
  CONSTRAINT bookings_total_amount_non_negative
    CHECK (total_amount >= 0)
);

COMMENT ON TABLE public.bookings IS
  'Client security bookings for one or more bodyguards (independent or company-managed) across one or more booking_slots.';
COMMENT ON COLUMN public.bookings.bodyguard_ids IS
  'Ordered list of public.bodyguards(id) assigned to this booking.';
COMMENT ON COLUMN public.bookings.hourly_rates IS
  'Per-hour rate for each bodyguard in bodyguard_ids, matched by array index.';
COMMENT ON COLUMN public.bookings.applied_offer_id IS
  'Optional offer/promo ID applied to this booking (FK to be added when offers table is created).';
COMMENT ON COLUMN public.bookings.calculated_duration IS
  'Total calculated booking duration in hours across all booking_slots.';
COMMENT ON COLUMN public.bookings.tax_percent IS
  'Applied tax percentage (0-100). Defaults to 0.';
COMMENT ON COLUMN public.bookings.platform_commission IS
  'Platform commission rate/percentage applied to the booking. Defaults to 0.';

CREATE TABLE IF NOT EXISTS public.booking_slots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  bodyguard_id UUID NULL REFERENCES public.bodyguards(id) ON DELETE SET NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  hours NUMERIC(10, 2) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT booking_slots_end_date_after_start_date
    CHECK (end_date >= start_date),
  CONSTRAINT booking_slots_end_after_start
    CHECK ((end_date + end_time) > (start_date + start_time)),
  CONSTRAINT booking_slots_hours_positive
    CHECK (hours > 0)
);

COMMENT ON TABLE public.booking_slots IS
  'Scheduled date/time windows belonging to a booking.';
COMMENT ON COLUMN public.booking_slots.hours IS
  'Number of hours for this slot.';

-- 3. Indexes -------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_bookings_customer_id
  ON public.bookings(customer_id);

CREATE INDEX IF NOT EXISTS idx_bookings_company_id
  ON public.bookings(company_id)
  WHERE company_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_bookings_bodyguard_ids
  ON public.bookings USING GIN (bodyguard_ids);

CREATE INDEX IF NOT EXISTS idx_bookings_status
  ON public.bookings(status);

CREATE INDEX IF NOT EXISTS idx_bookings_created_at
  ON public.bookings(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_booking_slots_booking_id
  ON public.booking_slots(booking_id);

CREATE INDEX IF NOT EXISTS idx_booking_slots_bodyguard_id
  ON public.booking_slots(bodyguard_id)
  WHERE bodyguard_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_booking_slots_start_date_time
  ON public.booking_slots(start_date, start_time);

-- 4. Triggers ------------------------------------------------------------------
DROP TRIGGER IF EXISTS set_bookings_updated_at ON public.bookings;
CREATE TRIGGER set_bookings_updated_at
BEFORE UPDATE ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS set_booking_slots_updated_at ON public.booking_slots;
CREATE TRIGGER set_booking_slots_updated_at
BEFORE UPDATE ON public.booking_slots
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 5. Row Level Security --------------------------------------------------------
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.booking_slots ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON public.bookings, public.booking_slots
  TO authenticated, service_role;

-- Bookings policies
DROP POLICY IF EXISTS "Customers can view own bookings" ON public.bookings;
CREATE POLICY "Customers can view own bookings"
  ON public.bookings
  FOR SELECT
  TO authenticated
  USING (customer_id = auth.uid());

DROP POLICY IF EXISTS "Bodyguards can view assigned bookings" ON public.bookings;
CREATE POLICY "Bodyguards can view assigned bookings"
  ON public.bookings
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.bodyguards b
      WHERE b.user_id = auth.uid()
        AND b.id = ANY(bookings.bodyguard_ids)
    )
  );

DROP POLICY IF EXISTS "Companies can view their bookings" ON public.bookings;
CREATE POLICY "Companies can view their bookings"
  ON public.bookings
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.companies c
      WHERE c.user_id = auth.uid()
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1
            FROM public.bodyguards b
            WHERE b.company_id = c.id
              AND b.id = ANY(bookings.bodyguard_ids)
          )
        )
    )
  );

DROP POLICY IF EXISTS "Admins can view all bookings" ON public.bookings;
CREATE POLICY "Admins can view all bookings"
  ON public.bookings
  FOR SELECT
  TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "Customers can create own bookings" ON public.bookings;
CREATE POLICY "Customers can create own bookings"
  ON public.bookings
  FOR INSERT
  TO authenticated
  WITH CHECK (customer_id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Booking participants and admins can update bookings" ON public.bookings;
CREATE POLICY "Booking participants and admins can update bookings"
  ON public.bookings
  FOR UPDATE
  TO authenticated
  USING (
    customer_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1
      FROM public.bodyguards b
      WHERE b.user_id = auth.uid()
        AND b.id = ANY(bookings.bodyguard_ids)
    )
    OR EXISTS (
      SELECT 1
      FROM public.companies c
      WHERE c.user_id = auth.uid()
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1
            FROM public.bodyguards b
            WHERE b.company_id = c.id
              AND b.id = ANY(bookings.bodyguard_ids)
          )
        )
    )
  )
  WITH CHECK (
    customer_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1
      FROM public.bodyguards b
      WHERE b.user_id = auth.uid()
        AND b.id = ANY(bookings.bodyguard_ids)
    )
    OR EXISTS (
      SELECT 1
      FROM public.companies c
      WHERE c.user_id = auth.uid()
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1
            FROM public.bodyguards b
            WHERE b.company_id = c.id
              AND b.id = ANY(bookings.bodyguard_ids)
          )
        )
    )
  );

DROP POLICY IF EXISTS "Admins can delete bookings" ON public.bookings;
CREATE POLICY "Admins can delete bookings"
  ON public.bookings
  FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- Booking slots policies (inherit access from parent booking)
DROP POLICY IF EXISTS "Users can view slots of accessible bookings" ON public.booking_slots;
CREATE POLICY "Users can view slots of accessible bookings"
  ON public.booking_slots
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.bookings bk
      WHERE bk.id = booking_slots.booking_id
    )
  );

DROP POLICY IF EXISTS "Customers and admins can insert booking slots" ON public.booking_slots;
CREATE POLICY "Customers and admins can insert booking slots"
  ON public.booking_slots
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.bookings bk
      WHERE bk.id = booking_slots.booking_id
        AND (bk.customer_id = auth.uid() OR public.is_admin())
    )
  );

DROP POLICY IF EXISTS "Admins can update booking slots" ON public.booking_slots;
CREATE POLICY "Admins can update booking slots"
  ON public.booking_slots
  FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Admins can delete booking slots" ON public.booking_slots;
CREATE POLICY "Admins can delete booking slots"
  ON public.booking_slots
  FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- 6. Realtime ------------------------------------------------------------------
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.bookings;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.booking_slots;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;
