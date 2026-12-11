-- ==============================================================================
-- MIGRATION: Add 'registration' to transaction_reference_type and
--            'registration_payment' to transaction_reason.
-- ==============================================================================

ALTER TYPE public.transaction_reference_type ADD VALUE IF NOT EXISTS 'registration';
ALTER TYPE public.transaction_reason ADD VALUE IF NOT EXISTS 'registration_payment';
