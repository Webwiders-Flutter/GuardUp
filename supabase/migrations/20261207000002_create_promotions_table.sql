-- ==============================================================================
-- MIGRATION: Create public.promotions (company ads)
--
-- Full write-up: documentation/promotions.md
--
-- 1. Enum: promotion_status
-- 2. Table + constraints + indexes
-- 3. Triggers: price and run dates from admin_settings, updated_at
-- 4. RLS
-- ==============================================================================

-- 1. Enum ----------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.promotion_status AS ENUM ('ACTIVE', 'DEACTIVE');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- 2. Table ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.promotions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
  banner_url TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT NULL,
  -- Both dates are inclusive. Filled by set_promotion_terms() when omitted.
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  -- Fee at the time of applying; later changes to ad_fee do not affect it.
  amount NUMERIC(10, 2) NOT NULL,
  status public.promotion_status NOT NULL DEFAULT 'ACTIVE'::public.promotion_status,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT promotions_banner_url_not_blank CHECK (length(btrim(banner_url)) > 0),
  CONSTRAINT promotions_title_not_blank CHECK (length(btrim(title)) > 0),
  CONSTRAINT promotions_end_date_after_start_date CHECK (end_date >= start_date),
  CONSTRAINT promotions_amount_non_negative CHECK (amount >= 0)
);

COMMENT ON TABLE public.promotions IS
  'Ads bought by security companies. An ad is live when status is ACTIVE and today (IST) is within start_date..end_date.';

CREATE INDEX IF NOT EXISTS idx_promotions_company_created
  ON public.promotions (company_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_promotions_status_dates
  ON public.promotions (status, start_date, end_date);

-- 3. Triggers ------------------------------------------------------------------
-- A company must not choose its own price, run length or a past start date, so
-- those are set here for everyone except admins and the service role.
CREATE OR REPLACE FUNCTION public.set_promotion_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_today DATE := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date;
  v_fee NUMERIC(10, 2);
  v_days INTEGER;
  v_is_admin BOOLEAN := COALESCE(public.is_admin(), false);
BEGIN
  SELECT s.ad_fee, s.ad_duration_days
    INTO STRICT v_fee, v_days
    FROM public.admin_settings s;

  NEW.start_date := COALESCE(NEW.start_date, v_today);

  IF NOT v_is_admin THEN
    IF NEW.start_date < v_today THEN
      RAISE EXCEPTION 'Promotion start date cannot be in the past';
    END IF;
    NEW.amount := v_fee;
    NEW.end_date := NEW.start_date + (v_days - 1);
    NEW.status := 'ACTIVE';
  ELSE
    NEW.amount := COALESCE(NEW.amount, v_fee);
    NEW.end_date := COALESCE(NEW.end_date, NEW.start_date + (v_days - 1));
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS set_promotions_terms ON public.promotions;
CREATE TRIGGER set_promotions_terms
BEFORE INSERT ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.set_promotion_terms();

DROP TRIGGER IF EXISTS set_promotions_updated_at ON public.promotions;
CREATE TRIGGER set_promotions_updated_at
BEFORE UPDATE ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 4. Row Level Security --------------------------------------------------------
ALTER TABLE public.promotions ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON public.promotions
  TO authenticated, service_role;

DROP POLICY IF EXISTS "Users can view live promotions" ON public.promotions;
CREATE POLICY "Users can view live promotions"
  ON public.promotions
  FOR SELECT
  TO authenticated
  USING (
    status = 'ACTIVE'
    AND (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
      BETWEEN start_date AND end_date
    AND EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id
        AND public.account_status(c) = 'ACTIVE'
    )
  );

DROP POLICY IF EXISTS "Companies can view own promotions" ON public.promotions;
CREATE POLICY "Companies can view own promotions"
  ON public.promotions
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id AND c.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Active companies can apply for promotions" ON public.promotions;
CREATE POLICY "Active companies can apply for promotions"
  ON public.promotions
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id
        AND c.user_id = auth.uid()
        AND public.account_status(c) = 'ACTIVE'
    )
  );

-- Companies get no update / delete policy: price, dates and status stay as sold.
DROP POLICY IF EXISTS "Admins have full access to promotions" ON public.promotions;
CREATE POLICY "Admins have full access to promotions"
  ON public.promotions
  FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

NOTIFY pgrst, 'reload schema';
