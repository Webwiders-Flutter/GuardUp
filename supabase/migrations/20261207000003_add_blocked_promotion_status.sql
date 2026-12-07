-- =============================================================================
-- MIGRATION: Add BLOCKED to public.promotion_status
--
-- BLOCKED is an ad taken down by an admin. DEACTIVE stays the company's own
-- on/off switch.
--
-- On its own: a new enum value cannot be used in the transaction that adds it.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

ALTER TYPE public.promotion_status ADD VALUE IF NOT EXISTS 'BLOCKED';
