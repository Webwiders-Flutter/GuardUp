-- ==============================================================================
-- MIGRATION: Realtime for booking_location_shares
--
-- The customer's tracking screen streams the rows of one booking
-- (supabase `.from(...).stream(primaryKey: ['id']).eq('booking_id', id)`).
-- Realtime applies the table's SELECT policy, so a subscriber only receives
-- the rows of bookings they can see.
-- ==============================================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'booking_location_shares'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.booking_location_shares;
  END IF;
EXCEPTION WHEN undefined_object THEN
  NULL; -- no supabase_realtime publication (plain Postgres, e.g. tests)
END $$;
