import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import type Stripe from "https://esm.sh/stripe@17.5.0?target=denonext";

import { json } from "../_shared/http.ts";
import { getStripe } from "../_shared/stripe.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const signature = req.headers.get("stripe-signature");
  const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET");
  if (!signature || !webhookSecret) {
    return json({ error: "Missing Stripe webhook signature or secret" }, 400);
  }

  const rawBody = await req.text();
  const stripe = getStripe();

  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(rawBody, signature, webhookSecret);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Invalid signature";
    return json({ error: `Webhook signature verification failed: ${message}` }, 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const adminClient = createClient(supabaseUrl, serviceKey);

  switch (event.type) {
    case "payment_intent.succeeded": {
      const pi = event.data.object as Stripe.PaymentIntent;
      const referenceType = pi.metadata?.reference_type ?? "booking";
      const userId = pi.metadata?.user_id;
      const amount = Number(((pi.amount_received || pi.amount) / 100).toFixed(2));

      if (!userId) {
        return json({ received: true, skipped: "missing user_id metadata" });
      }

      if (referenceType === "registration") {
        const nowIso = new Date().toISOString();
        const { error: userUpdateError } = await adminClient
          .from("users")
          .update({
            status: "PENDING_APPROVAL",
            updated_at: nowIso,
            metadata: {
              payment_status: "PAID",
              payment_id: pi.id,
              payment_reference: pi.id,
              payment_amount: amount,
              payment_currency: pi.currency.toUpperCase(),
              payment_date: nowIso,
            },
          })
          .eq("id", userId)
          .neq("status", "ACTIVE");

        if (userUpdateError) {
          return json({ error: userUpdateError.message }, 500);
        }

        const { data: existingTx } = await adminClient
          .from("transactions")
          .select("id")
          .eq("gateway", "stripe")
          .eq("gateway_id", pi.id)
          .eq("type", "debit")
          .maybeSingle();

        if (!existingTx) {
          const { error: txError } = await adminClient
            .from("transactions")
            .insert({
              user_id: userId,
              amount,
              currency: pi.currency,
              type: "debit",
              status: "completed",
              reason: "registration_payment",
              title: "Registration Fee",
              reference_id: userId,
              reference_type: "registration",
              gateway: "stripe",
              gateway_id: pi.id,
            });

          if (txError && txError.code !== "23505") {
            return json({ error: txError.message }, 500);
          }
        }

        // Also credit admin for the registration fee.
        const { data: adminUser } = await adminClient
          .from("users")
          .select("id")
          .eq("role", "ADMIN")
          .neq("status", "DELETED")
          .order("created_at", { ascending: true })
          .limit(1)
          .maybeSingle();

        if (adminUser?.id) {
          const { data: existingAdminTx } = await adminClient
            .from("transactions")
            .select("id")
            .eq("gateway", "stripe")
            .eq("gateway_id", pi.id)
            .eq("type", "credit")
            .maybeSingle();

          if (!existingAdminTx) {
            const { error: adminTxError } = await adminClient
              .from("transactions")
              .insert({
                user_id: adminUser.id,
                amount,
                currency: pi.currency,
                type: "credit",
                status: "completed",
                reason: "registration_payment",
                title: "Registration Fee",
                reference_id: userId,
                reference_type: "registration",
                gateway: "stripe",
                gateway_id: pi.id,
              });

            if (adminTxError && adminTxError.code !== "23505") {
              return json({ error: adminTxError.message }, 500);
            }
          }
        }
        break;
      }

      if (referenceType === "promotion") {
        const { data: existingTx } = await adminClient
          .from("transactions")
          .select("id")
          .eq("gateway", "stripe")
          .eq("gateway_id", pi.id)
          .eq("type", "debit")
          .maybeSingle();

        if (!existingTx) {
          const { error: txError } = await adminClient
            .from("transactions")
            .insert({
              user_id: userId,
              amount,
              currency: pi.currency,
              type: "debit",
              status: "completed",
              reason: "promotion_payment",
              title: "Advertisement Fee",
              reference_id: userId,
              reference_type: "promotion",
              gateway: "stripe",
              gateway_id: pi.id,
            });

          if (txError && txError.code !== "23505") {
            return json({ error: txError.message }, 500);
          }
        }

        // Also credit admin for the promotion fee.
        const { data: adminUser } = await adminClient
          .from("users")
          .select("id")
          .eq("role", "ADMIN")
          .neq("status", "DELETED")
          .order("created_at", { ascending: true })
          .limit(1)
          .maybeSingle();

        if (adminUser?.id) {
          const { data: existingAdminTx } = await adminClient
            .from("transactions")
            .select("id")
            .eq("gateway", "stripe")
            .eq("gateway_id", pi.id)
            .eq("type", "credit")
            .maybeSingle();

          if (!existingAdminTx) {
            const { error: adminTxError } = await adminClient
              .from("transactions")
              .insert({
                user_id: adminUser.id,
                amount,
                currency: pi.currency,
                type: "credit",
                status: "completed",
                reason: "promotion_payment",
                title: "Advertisement Fee",
                reference_id: userId,
                reference_type: "promotion",
                gateway: "stripe",
                gateway_id: pi.id,
              });

            if (adminTxError && adminTxError.code !== "23505") {
              return json({ error: adminTxError.message }, 500);
            }
          }
        }
        break;
      }

      const bookingId = pi.metadata?.booking_id;
      const bookingNumber = pi.metadata?.booking_number;

      if (!bookingId) {
        return json({ received: true, skipped: "missing booking metadata" });
      }

      // Transition PAYMENT_PENDING -> PENDING (triggers provider notification).
      const { error: updateError } = await adminClient
        .from("bookings")
        .update({ status: "PENDING", updated_at: new Date().toISOString() })
        .eq("id", bookingId)
        .eq("status", "PAYMENT_PENDING");

      if (updateError) {
        return json({ error: updateError.message }, 500);
      }

      // Record customer debit transaction (idempotent check against partial unique index).
      const { data: existingTx } = await adminClient
        .from("transactions")
        .select("id")
        .eq("gateway", "stripe")
        .eq("gateway_id", pi.id)
        .eq("type", "debit")
        .maybeSingle();

      if (!existingTx) {
        const { error: txError } = await adminClient
          .from("transactions")
          .insert({
            user_id: userId,
            amount,
            currency: pi.currency,
            type: "debit",
            status: "completed",
            reason: "booking_payment",
            title: `Booking ${bookingNumber || bookingId} payment`,
            reference_id: bookingId,
            reference_type: "booking",
            gateway: "stripe",
            gateway_id: pi.id,
          });

        if (txError && txError.code !== "23505") {
          return json({ error: txError.message }, 500);
        }
      }
      break;
    }

    case "payment_intent.payment_failed":
    case "payment_intent.canceled": {
      const pi = event.data.object as Stripe.PaymentIntent;
      const bookingId = pi.metadata?.booking_id;
      if (bookingId) {
        await adminClient
          .from("bookings")
          .delete()
          .eq("id", bookingId)
          .eq("status", "PAYMENT_PENDING");
      }
      break;
    }

    default:
      break;
  }

  return json({ received: true });
});
