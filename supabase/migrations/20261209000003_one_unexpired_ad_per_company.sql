-- A company may have only one ad that has not passed its end date, whatever its
-- status. See documentation/promotions.md.

CREATE OR REPLACE FUNCTION public.enforce_single_unexpired_promotion()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Two inserts for one company wait for each other here.
  PERFORM 1 FROM public.companies WHERE id = NEW.company_id FOR NO KEY UPDATE;

  IF EXISTS (
    SELECT 1
    FROM public.promotions p
    WHERE p.company_id = NEW.company_id
      AND p.id <> NEW.id
      AND p.end_date >= (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
  ) THEN
    RAISE EXCEPTION 'You can run only one ad at a time. Create a new one after your current ad expires.'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.enforce_single_unexpired_promotion()
FROM PUBLIC, anon, authenticated;

-- AFTER, so row level security has already accepted the row.
DROP TRIGGER IF EXISTS enforce_single_unexpired_promotion ON public.promotions;
CREATE TRIGGER enforce_single_unexpired_promotion
AFTER INSERT ON public.promotions
FOR EACH ROW
EXECUTE FUNCTION public.enforce_single_unexpired_promotion();
