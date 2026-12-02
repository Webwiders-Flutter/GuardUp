-- ==============================================================================
-- MIGRATION: Add gender column to public.bodyguards and sync with public.users
--
-- Why:
--   1. Company-managed bodyguards (user_id IS NULL) have no public.users row,
--      so they need gender stored directly on public.bodyguards.
--   2. Self-registered bodyguards (user_id IS NOT NULL) keep public.users as
--      their identity source of truth; sync_bodyguard_identity() and
--      push_user_identity_to_bodyguard() copy users.gender -> bodyguards.gender.
--   3. Filtering by gender now uses the real bodyguards.gender column, so it
--      also works on RPC queries like bodyguards_available_for_slots.
-- ==============================================================================

-- 1. Add gender column to public.bodyguards
ALTER TABLE public.bodyguards
  ADD COLUMN IF NOT EXISTS gender public.gender_type NULL;

COMMENT ON COLUMN public.bodyguards.gender IS
  'Bodyguard gender. Self-registered: synced from public.users.gender. Company-managed: edited directly on the bodyguard profile.';

-- 2. Drop the computed field function now that gender is a real column
DROP FUNCTION IF EXISTS public.gender(public.bodyguards);

-- 3. Sync users.gender -> bodyguards.gender
CREATE OR REPLACE FUNCTION public.sync_bodyguard_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user record;
BEGIN
  IF NEW.user_id IS NOT NULL THEN
    SELECT name, profile_image_url, gender, status, rejection_reason INTO v_user
    FROM public.users
    WHERE id = NEW.user_id;

    IF FOUND THEN
      NEW.name := COALESCE(v_user.name, '');
      NEW.profile_image_url := v_user.profile_image_url;
      NEW.gender := v_user.gender;
      NEW.status := v_user.status;
      NEW.rejection_reason := v_user.rejection_reason;
    END IF;
  END IF;

  NEW.name := COALESCE(btrim(NEW.name), '');
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.push_user_identity_to_bodyguard()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.name IS DISTINCT FROM OLD.name
     OR NEW.profile_image_url IS DISTINCT FROM OLD.profile_image_url
     OR NEW.gender IS DISTINCT FROM OLD.gender
     OR NEW.status IS DISTINCT FROM OLD.status
     OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason THEN
    -- trg_bodyguards_sync_identity copies the new values in.
    UPDATE public.bodyguards SET updated_at = NOW() WHERE user_id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_users_push_identity_to_bodyguard ON public.users;
CREATE TRIGGER trg_users_push_identity_to_bodyguard
AFTER UPDATE OF name, profile_image_url, gender, status, rejection_reason ON public.users
FOR EACH ROW EXECUTE FUNCTION public.push_user_identity_to_bodyguard();

-- 4. Backfill existing self-registered bodyguards
UPDATE public.bodyguards b
SET gender = u.gender
FROM public.users u
WHERE b.user_id IS NOT NULL
  AND b.user_id = u.id
  AND b.gender IS DISTINCT FROM u.gender;

NOTIFY pgrst, 'reload schema';
