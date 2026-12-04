-- ==============================================================================
-- MIGRATION: Create public.saved table for customer saved guards & companies
-- ==============================================================================

-- 1. Enum ----------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.saved_reference_type AS ENUM (
    'GUARD',
    'COMPANY'
  );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- 2. Table ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.saved (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  reference_id UUID NOT NULL,
  reference_type public.saved_reference_type NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT saved_unique_customer_reference
    UNIQUE (customer_id, reference_id, reference_type)
);

COMMENT ON TABLE public.saved IS
  'Customer bookmarked/saved bodyguards and security companies.';
COMMENT ON COLUMN public.saved.customer_id IS
  'Customer user ID (public.users.id) who saved the item.';
COMMENT ON COLUMN public.saved.reference_id IS
  'ID of the referenced bodyguard (public.bodyguards.id) or company (public.companies.id).';
COMMENT ON COLUMN public.saved.reference_type IS
  'Target entity type: GUARD or COMPANY.';

CREATE INDEX IF NOT EXISTS idx_saved_customer_created
  ON public.saved (customer_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_saved_reference
  ON public.saved (reference_id, reference_type);

-- 3. Trigger -------------------------------------------------------------------
DROP TRIGGER IF EXISTS set_saved_updated_at ON public.saved;
CREATE TRIGGER set_saved_updated_at
BEFORE UPDATE ON public.saved
FOR EACH ROW
EXECUTE FUNCTION public.handle_updated_at();

-- 4. Row Level Security --------------------------------------------------------
ALTER TABLE public.saved ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON public.saved
  TO authenticated, service_role;

DROP POLICY IF EXISTS "Customers can view own saved items" ON public.saved;
CREATE POLICY "Customers can view own saved items"
  ON public.saved
  FOR SELECT
  TO authenticated
  USING (customer_id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Customers can insert own saved items" ON public.saved;
CREATE POLICY "Customers can insert own saved items"
  ON public.saved
  FOR INSERT
  TO authenticated
  WITH CHECK (customer_id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Customers can update own saved items" ON public.saved;
CREATE POLICY "Customers can update own saved items"
  ON public.saved
  FOR UPDATE
  TO authenticated
  USING (customer_id = auth.uid() OR public.is_admin())
  WITH CHECK (customer_id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Customers can delete own saved items" ON public.saved;
CREATE POLICY "Customers can delete own saved items"
  ON public.saved
  FOR DELETE
  TO authenticated
  USING (customer_id = auth.uid() OR public.is_admin());

NOTIFY pgrst, 'reload schema';
