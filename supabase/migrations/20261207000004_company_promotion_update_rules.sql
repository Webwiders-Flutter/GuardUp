-- =============================================================================
-- MIGRATION: Let companies edit and switch their own promotions
--
-- 1. Policy: a company updates its own ads, never a BLOCKED one, and cannot set
--    BLOCKED itself.
-- 2. Trigger: price and run dates stay as sold.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

-- 1. Policy --------------------------------------------------------------------
DROP POLICY IF EXISTS "Companies can update own promotions" ON public.promotions;
CREATE POLICY "Companies can update own promotions"
  ON public.promotions
  FOR UPDATE
  TO authenticated
  USING (
    status <> 'BLOCKED'
    AND EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id AND c.user_id = auth.uid()
    )
  )
  WITH CHECK (
    status <> 'BLOCKED'
    AND EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id AND c.user_id = auth.uid()
    )
  );

-- 2. Trigger -------------------------------------------------------------------
-- RLS cannot restrict columns, so the sold terms are guarded here.
CREATE OR REPLACE FUNCTION public.protect_promotion_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF COALESCE(public.is_admin(), false) THEN
    RETURN NEW;
  END IF;

  IF (NEW.company_id, NEW.start_date, NEW.end_date, NEW.amount, NEW.created_at)
    IS DISTINCT FROM
     (OLD.company_id, OLD.start_date, OLD.end_date, OLD.amount, OLD.created_at)
  THEN
    RAISE EXCEPTION 'Promotion price and dates cannot be changed';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_promotions_terms ON public.promotions;
CREATE TRIGGER protect_promotions_terms
BEFORE UPDATE ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.protect_promotion_terms();

NOTIFY pgrst, 'reload schema';
