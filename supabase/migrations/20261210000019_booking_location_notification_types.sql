-- ==============================================================================
-- MIGRATION: Notification types for live location sharing
--
-- Kept apart from 20261210000020_booking_location_notifications.sql: the new
-- values must be committed before they are used.
-- ==============================================================================

ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_LOCATION_REQUESTED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_LOCATION_APPROVED';
ALTER TYPE public.notification_type ADD VALUE IF NOT EXISTS 'BOOKING_LOCATION_REJECTED';
