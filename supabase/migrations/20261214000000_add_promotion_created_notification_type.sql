-- =============================================================================
-- MIGRATION: Notification type for an ad created by an admin
--
-- Kept apart from 20261214000001: a new enum value must be committed before it
-- can be used.
-- =============================================================================

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'PROMOTION_CREATED';
