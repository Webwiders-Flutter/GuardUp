-- ==============================================================================
-- MIGRATION: Add a subject to public.contact_us
--
-- Why:
--   Support requests had only a free-text message. A short subject lets the
--   admin triage the list (for example "Account suspended") and lets the app
--   pre-fill it from the screen the user came from. Nullable: older rows and
--   guest requests have none.
-- ==============================================================================

ALTER TABLE public.contact_us
  ADD COLUMN IF NOT EXISTS subject TEXT;

COMMENT ON COLUMN public.contact_us.subject IS
  'Short subject of the request; NULL for requests sent before it existed.';

NOTIFY pgrst, 'reload schema';
