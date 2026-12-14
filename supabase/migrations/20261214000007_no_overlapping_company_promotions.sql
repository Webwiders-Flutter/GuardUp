-- =============================================================================
-- MIGRATION: A company's advertisements must not share a day
--
-- Replaces the "one unexpired advertisement" rule of 20261209000003: a company
-- may now have several, as long as their run dates do not overlap. Status does
-- not matter, since a switched off advertisement can be switched on again.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

DROP TRIGGER IF EXISTS enforce_single_unexpired_promotion ON public.promotions;
DROP FUNCTION IF EXISTS public.enforce_single_unexpired_promotion();

CREATE OR REPLACE FUNCTION public.enforce_no_overlapping_promotion()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Two writes for one company wait for each other here.
  PERFORM 1 FROM public.companies WHERE id = NEW.company_id FOR NO KEY UPDATE;

  IF EXISTS (
    SELECT 1
    FROM public.promotions p
    WHERE p.company_id = NEW.company_id
      AND p.id <> NEW.id
      AND p.start_date <= NEW.end_date
      AND p.end_date >= NEW.start_date
  ) THEN
    RAISE EXCEPTION 'Another advertisement already runs on some of these dates.'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.enforce_no_overlapping_promotion()
FROM PUBLIC, anon, authenticated;

-- AFTER, so row level security has already accepted the row.
DROP TRIGGER IF EXISTS enforce_no_overlapping_promotion ON public.promotions;
CREATE TRIGGER enforce_no_overlapping_promotion
AFTER INSERT OR UPDATE OF company_id, start_date, end_date ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.enforce_no_overlapping_promotion();
