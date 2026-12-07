-- ==============================================================================
-- MIGRATION: Drop duplicate expiry_date column from public.user_documents
-- (public.user_documents.valid_till is the canonical expiry date column)
-- ==============================================================================

ALTER TABLE public.user_documents
  DROP COLUMN IF EXISTS expiry_date;

NOTIFY pgrst, 'reload schema';
