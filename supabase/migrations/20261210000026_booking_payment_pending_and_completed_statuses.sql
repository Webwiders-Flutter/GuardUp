-- ==============================================================================
-- MIGRATION: Add PAYMENT_PENDING and COMPLETED values to public.booking_status
--
-- Kept separate from trigger/function updates because PostgreSQL forbids using
-- newly added enum values in the same transaction as ALTER TYPE ... ADD VALUE.
-- ==============================================================================

ALTER TYPE public.booking_status ADD VALUE IF NOT EXISTS 'PAYMENT_PENDING' BEFORE 'PENDING';
ALTER TYPE public.booking_status ADD VALUE IF NOT EXISTS 'COMPLETED';
