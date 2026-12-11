-- ==============================================================================
-- MIGRATION: Allow customers to delete their own PAYMENT_PENDING bookings
--            if they cancel or fail Stripe checkout before payment completes.
-- ==============================================================================

DROP POLICY IF EXISTS "Customers can delete own payment_pending bookings"
  ON public.bookings;

CREATE POLICY "Customers can delete own payment_pending bookings"
  ON public.bookings
  FOR DELETE
  TO authenticated
  USING (
    customer_id = auth.uid()
    AND status = 'PAYMENT_PENDING'::public.booking_status
  );
