-- ==============================================================================
-- MIGRATION: Add expiry_date and is_lifetime to public.user_documents
-- ==============================================================================

ALTER TABLE public.user_documents
  ADD COLUMN IF NOT EXISTS expiry_date DATE NULL,
  ADD COLUMN IF NOT EXISTS is_lifetime BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN public.user_documents.expiry_date IS
  'Optional expiration date of the uploaded document; NULL when not applicable or lifetime.';
COMMENT ON COLUMN public.user_documents.is_lifetime IS
  'Whether the document has lifetime validity and does not expire.';

NOTIFY pgrst, 'reload schema';
