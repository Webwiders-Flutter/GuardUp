-- ==============================================================================
-- MIGRATION: Add DOCUMENT_RESUBMIT_APPROVED notification type
--
-- PostgreSQL requires ALTER TYPE ... ADD VALUE to be committed before the new
-- value is referenced in a trigger function (SQLSTATE 55P04).
-- ==============================================================================

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'DOCUMENT_RESUBMIT_APPROVED';
