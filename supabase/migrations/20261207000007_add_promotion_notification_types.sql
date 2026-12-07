-- =============================================================================
-- MIGRATION: Notification types for suspended / restored ads
--
-- Kept apart from 20261207000008: a new enum value must be committed before it
-- can be used.
-- =============================================================================

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'PROMOTION_SUSPENDED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'PROMOTION_RESTORED';
