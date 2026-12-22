-- ==============================================================================
-- MIGRATION: PROFILE permission resource ("My Account" of a sub-admin)
--
-- Lets the super admin decide, per admin role, whether a sub-admin can open
-- My Account (READ) and change their own name, email and phone (UPDATE).
--
-- A new enum value cannot be used in the transaction that adds it, so the
-- backfill and the guard live in the next migration.
-- ==============================================================================

ALTER TYPE public.permission_resource ADD VALUE IF NOT EXISTS 'PROFILE';
