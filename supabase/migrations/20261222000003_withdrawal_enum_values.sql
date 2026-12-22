-- ==============================================================================
-- MIGRATION: Enum values for withdrawals
--
--   transaction_status   + 'rejected'   a withdrawal the admin rejected
--   permission_resource  + 'WITHDRAWALS' who may accept / reject requests
--
-- A new enum value cannot be used in the transaction that adds it, so the table,
-- functions and notifications are in the next migration.
-- ==============================================================================

ALTER TYPE public.transaction_status ADD VALUE IF NOT EXISTS 'rejected';
ALTER TYPE public.permission_resource ADD VALUE IF NOT EXISTS 'WITHDRAWALS';
