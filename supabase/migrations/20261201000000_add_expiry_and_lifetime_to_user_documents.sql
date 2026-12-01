-- ==============================================================================
-- MIGRATION: Add is_lifetime to public.user_documents (valid_till is already
-- the single expiry date column on user_documents)
-- ==============================================================================

ALTER TABLE public.user_documents
  ADD COLUMN IF NOT EXISTS is_lifetime BOOLEAN NOT NULL DEFAULT false,
  DROP COLUMN IF EXISTS expiry_date;

COMMENT ON COLUMN public.user_documents.is_lifetime IS
  'Whether the document has lifetime validity and does not expire.';

NOTIFY pgrst, 'reload schema';
