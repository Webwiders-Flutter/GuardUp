import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import type Stripe from "https://esm.sh/stripe@17.5.0?target=denonext";

import { json } from "../_shared/http.ts";
import { getStripe } from "../_shared/stripe.ts";

/** Midnight UTC of today. */
function utcToday(): Date {
  const now = new Date();
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
}

/** [date] plus whole months; a day past the end of the month clamps (31 Jan + 1 month = 28 Feb). */
function addMonths(date: Date, months: number): Date {
  const result = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + months, 1));
  const lastDay = new Date(
    Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0),
  ).getUTCDate();
  result.setUTCDate(Math.min(date.getUTCDate(), lastDay));
  return result;
}

/** `YYYY-MM-DD` of a UTC date. */
function isoDay(date: Date): string {
  return date.toISOString().slice(0, 10);
}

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

      if (referenceType === "membership") {
        const planId = pi.metadata?.plan_id;
        if (!planId) {
          return json({ received: true, skipped: "missing plan metadata" });
        }

        // A repeated webhook delivery must not create a second membership.
        const { data: existing } = await adminClient
          .from("user_memberships")
          .select("id")
          .eq("payment_intent_id", pi.id)
          .maybeSingle();
        if (existing) break;

        const { data: plan, error: planError } = await adminClient
          .from("membership_plans")
          .select("*")
          .eq("id", planId)
          .maybeSingle();
        if (planError) return json({ error: planError.message }, 500);
        if (!plan) {
          return json({ received: true, skipped: "membership plan not found" });
        }

        // An upgrade: the old membership becomes 'upgraded' and a new one is
        // inserted in one transaction, with the dates quoted when paying.
        const upgradeFrom = pi.metadata?.upgrade_from_membership_id;
        if (upgradeFrom) {
          const { error: upgradeError } = await adminClient.rpc(
            "upgrade_user_membership",
            {
              p_old_id: upgradeFrom,
              p_user_id: userId,
              p_plan_id: plan.id,
              p_amount: amount,
              p_start: pi.metadata?.new_start,
              p_end: pi.metadata?.new_end,
              p_payment_intent_id: pi.id,
            },
          );
          if (upgradeError) return json({ error: upgradeError.message }, 500);
          break;
        }

        // Whole days on the UTC clock; the last day is inclusive, so a
        // membership bought on 16 Dec runs 16 Dec .. 15 Jan.
        const start = utcToday();
        const end = addMonths(start, 1);
        end.setUTCDate(end.getUTCDate() - 1);

        // The database trigger records the buyer's debit and the admin's credit.
        const { error: membershipError } = await adminClient
          .from("user_memberships")
          .insert({
            user_id: userId,
            plan_id: plan.id,
            amount,
            start_date: isoDay(start),
            end_date: isoDay(end),
            plan_snapshot: plan,
            payment_intent_id: pi.id,
          });

        if (membershipError && membershipError.code !== "23505") {
          return json({ error: membershipError.message }, 500);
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
