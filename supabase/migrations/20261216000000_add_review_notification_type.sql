-- ==============================================================================
-- MIGRATION: 'REVIEW' notification type
--
-- PostgreSQL requires ALTER TYPE ... ADD VALUE to be committed before the value
-- is used, so it lives in its own file. Used by 20261216000001.
-- ==============================================================================

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'REVIEW';
