-- =============================================================================
-- MIGRATION: A promotion can be published without a banner
--
-- The not-blank check stays: a banner is either a link or NULL.
-- =============================================================================

ALTER TABLE public.promotions ALTER COLUMN banner_url DROP NOT NULL;

NOTIFY pgrst, 'reload schema';
