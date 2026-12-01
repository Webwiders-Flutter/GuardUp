-- ==============================================================================
-- MIGRATION: Add RESUBMITTED / RESUBMIT_REJECTED enum values
--
-- PostgreSQL requires ALTER TYPE ... ADD VALUE to be committed before the new
-- values are referenced in policies or expressions (SQLSTATE 55P04).
-- ==============================================================================

ALTER TYPE public.document_status ADD VALUE IF NOT EXISTS 'RESUBMITTED';
ALTER TYPE public.document_status ADD VALUE IF NOT EXISTS 'RESUBMIT_REJECTED';

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'DOCUMENT_RESUBMIT_REJECTED';
