-- Live location tracking fields on bodyguards and shared-location approval
-- status/reason on bookings.

-- 1. Bodyguards: current coordinates and last update timestamp.
ALTER TABLE public.bodyguards
  ADD COLUMN IF NOT EXISTS current_lat DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS current_lng DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS last_location_updated_at TIMESTAMPTZ;

COMMENT ON COLUMN public.bodyguards.current_lat IS
  'Bodyguard current latitude for live location sharing.';
COMMENT ON COLUMN public.bodyguards.current_lng IS
  'Bodyguard current longitude for live location sharing.';
COMMENT ON COLUMN public.bodyguards.last_location_updated_at IS
  'Timestamp when current_lat/current_lng was last updated.';

-- 2. Bookings: shared location status enum, columns, and reason-clearing trigger.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_type WHERE typname = 'shared_location_status'
  ) THEN
    CREATE TYPE public.shared_location_status AS ENUM (
      'paused',
      'pending',
      'rejected',
      'approved'
    );
  END IF;
END $$;

ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS shared_location_status public.shared_location_status
    NOT NULL DEFAULT 'paused',
  ADD COLUMN IF NOT EXISTS share_location_reason TEXT;

COMMENT ON COLUMN public.bookings.shared_location_status IS
  'Approval state for sharing live location on this booking (paused, pending, rejected, approved).';
COMMENT ON COLUMN public.bookings.share_location_reason IS
  'Reason for requesting or rejecting location sharing; cleared when approved.';

CREATE OR REPLACE FUNCTION public.clear_share_location_reason_on_approve()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.shared_location_status = 'approved' THEN
    NEW.share_location_reason := NULL;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_clear_share_location_reason ON public.bookings;
CREATE TRIGGER trg_bookings_clear_share_location_reason
  BEFORE INSERT OR UPDATE OF shared_location_status, share_location_reason
  ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION public.clear_share_location_reason_on_approve();
