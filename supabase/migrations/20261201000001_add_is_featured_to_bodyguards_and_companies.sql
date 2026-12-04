-- ==============================================================================
-- MIGRATION: Add is_featured to public.bodyguards and public.companies
-- ==============================================================================

ALTER TABLE public.bodyguards
  ADD COLUMN IF NOT EXISTS is_featured BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE public.companies
  ADD COLUMN IF NOT EXISTS is_featured BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN public.bodyguards.is_featured IS
  'Whether the bodyguard is highlighted in featured listings.';
COMMENT ON COLUMN public.companies.is_featured IS
  'Whether the company is highlighted in featured listings.';

CREATE INDEX IF NOT EXISTS idx_bodyguards_is_featured
  ON public.bodyguards (is_featured)
  WHERE is_featured = true;

CREATE INDEX IF NOT EXISTS idx_companies_is_featured
  ON public.companies (is_featured)
  WHERE is_featured = true;

NOTIFY pgrst, 'reload schema';
