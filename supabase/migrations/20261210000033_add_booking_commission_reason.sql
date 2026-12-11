-- ==============================================================================
-- MIGRATION: Add 'booking_commission' to public.transaction_reason.
-- ==============================================================================

ALTER TYPE public.transaction_reason ADD VALUE IF NOT EXISTS 'booking_commission';
