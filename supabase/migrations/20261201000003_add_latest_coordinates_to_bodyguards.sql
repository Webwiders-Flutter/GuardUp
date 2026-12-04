-- ==============================================================================
-- MIGRATION: Add latest_lat and latest_lng to public.bodyguards
-- ==============================================================================

ALTER TABLE public.bodyguards
  ADD COLUMN IF NOT EXISTS latest_lat NUMERIC(10, 7) NULL,
  ADD COLUMN IF NOT EXISTS latest_lng NUMERIC(10, 7) NULL;

COMMENT ON COLUMN public.bodyguards.latest_lat IS
  'Latest reported latitude coordinate of the bodyguard.';
COMMENT ON COLUMN public.bodyguards.latest_lng IS
  'Latest reported longitude coordinate of the bodyguard.';

NOTIFY pgrst, 'reload schema';
