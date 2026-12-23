import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

import { authorizeSystemOrAdmin } from "../_shared/auth.ts";
import { corsHeaders, json } from "../_shared/http.ts";
import { getStripe } from "../_shared/stripe.ts";

/** Final states in which the customer gets the payment back. */
const REFUNDABLE_STATUSES = ["REJECTED", "CANCELLED", "EXPIRED"];

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  const auth = await authorizeSystemOrAdmin(req, supabaseUrl, serviceKey);
  if (!auth.authorized) {
    return json({ error: auth.error }, auth.status ?? 401);
  }

  const body = await req.json().catch(() => null);
  const bookingId = typeof body?.booking_id === "string"
    ? body.booking_id.trim()
    : (typeof body?.bookingId === "string" ? body.bookingId.trim() : "");

  if (!bookingId) {
    return json({ error: "booking_id is required" }, 400);
  }

  const adminClient = createClient(supabaseUrl, serviceKey);

  const { data: booking, error: bookingError } = await adminClient
    .from("bookings")
    .select("id, customer_id, booking_number, status")
    .eq("id", bookingId)
    .maybeSingle();

  if (bookingError) return json({ error: bookingError.message }, 500);
  if (!booking) return json({ error: "Booking not found" }, 404);
  if (!REFUNDABLE_STATUSES.includes(booking.status)) {
    return json({ skipped: `Booking is not ${REFUNDABLE_STATUSES.join(", ")}` });
  }

  // Idempotency: skip if a Stripe refund credit already exists for this booking.
  const { data: existingRefund } = await adminClient
    .from("transactions")
    .select("id")
    .eq("user_id", booking.customer_id)
    .eq("reference_type", "booking")
    .eq("reference_id", booking.id)
    .eq("type", "credit")
    .eq("gateway", "stripe")
    .maybeSingle();

  if (existingRefund) {
    return json({ skipped: "Refund already processed" });
  }

  // Find original Stripe debit transaction for this booking.
  const { data: debitTx, error: txError } = await adminClient
    .from("transactions")
    .select("id, amount, currency, gateway_id")
    .eq("user_id", booking.customer_id)
    .eq("reference_type", "booking")
    .eq("reference_id", booking.id)
    .eq("type", "debit")
    .eq("gateway", "stripe")
    .eq("status", "completed")
    .maybeSingle();

  if (txError) return json({ error: txError.message }, 500);
  if (!debitTx?.gateway_id) {
    return json({ skipped: "No Stripe payment found for booking" });
  }

  const stripe = getStripe();
  const refund = await stripe.refunds.create({
    payment_intent: debitTx.gateway_id,
    metadata: {
      booking_id: booking.id,
      booking_number: booking.booking_number ?? "",
      user_id: booking.customer_id,
    },
  });

  const { error: insertError } = await adminClient
    .from("transactions")
    .insert({
      user_id: booking.customer_id,
      amount: debitTx.amount,
      currency: debitTx.currency,
      type: "credit",
      status: "completed",
      reason: "booking_refund",
      title: `Refund for booking ${booking.booking_number || booking.id}`,
      reference_id: booking.id,
      reference_type: "booking",
      gateway: "stripe",
      gateway_id: refund.id,
    });

  if (insertError && insertError.code !== "23505") {
    return json({ error: insertError.message }, 500);
  }

  return json({ refunded: true, refundId: refund.id });
});
