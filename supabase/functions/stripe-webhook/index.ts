import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";
import type Stripe from "https://esm.sh/stripe@17.5.0?target=denonext";

import { json } from "../_shared/http.ts";
import { getStripe, refundPayment } from "../_shared/stripe.ts";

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

/** What a payment is for, taken from the PaymentIntent. */
interface Payment {
  intent: Stripe.PaymentIntent;
  userId: string;
  amount: number;
}

/**
 * Applies a payment with one of the `complete_*_payment` database functions
 * (see documentation/payments.md). A payment that can no longer be applied is
 * refunded. Throws on any error, so Stripe delivers the event again later.
 */
async function completeOrRefund(
  adminClient: SupabaseClient,
  payment: Payment,
  target: {
    rpc: string;
    args: Record<string, unknown>;
    referenceType: string;
    title: string;
  },
): Promise<void> {
  const { data: outcome, error } = await adminClient.rpc(target.rpc, {
    ...target.args,
    p_amount: payment.amount,
    p_currency: payment.intent.currency,
    p_gateway: "stripe",
    p_gateway_id: payment.intent.id,
  });
  if (error) throw new Error(`${target.rpc}: ${error.message}`);
  if (outcome === "refund") await giveBack(adminClient, payment, target);
}

/** Refunds a payment and records it as a debit and a credit of the payer. */
async function giveBack(
  adminClient: SupabaseClient,
  payment: Payment,
  target: { referenceType: string; title: string },
): Promise<void> {
  const refundId = await refundPayment(payment.intent.id);
  const { error } = await adminClient.rpc("record_refunded_payment", {
    p_user_id: payment.userId,
    p_amount: payment.amount,
    p_currency: payment.intent.currency,
    p_reference_type: target.referenceType,
    p_title: target.title,
    p_gateway: "stripe",
    p_gateway_id: payment.intent.id,
    p_refund_id: refundId,
  });
  if (error) throw new Error(`record_refunded_payment: ${error.message}`);
}

/** Applies `payment_intent.succeeded`. Returns why it was skipped, if it was. */
async function handleSucceeded(
  adminClient: SupabaseClient,
  intent: Stripe.PaymentIntent,
): Promise<string | null> {
  const metadata = intent.metadata ?? {};
  const userId = metadata.user_id;
  if (!userId) return "missing user_id metadata";

  const payment: Payment = {
    intent,
    userId,
    amount: Number(((intent.amount_received || intent.amount) / 100).toFixed(2)),
  };

  switch (metadata.reference_type ?? "booking") {
    case "registration":
      await completeOrRefund(adminClient, payment, {
        rpc: "complete_registration_payment",
        args: { p_user_id: userId },
        referenceType: "registration",
        title: "Registration Fee",
      });
      return null;

    case "promotion":
      await completeOrRefund(adminClient, payment, {
        rpc: "complete_promotion_payment",
        args: { p_order_id: metadata.promotion_id || null },
        referenceType: "promotion",
        title: "Advertisement Fee",
      });
      return null;

    case "membership":
      return await handleMembership(adminClient, payment);

    default: {
      const bookingId = metadata.booking_id;
      if (!bookingId) return "missing booking metadata";
      await completeOrRefund(adminClient, payment, {
        rpc: "complete_booking_payment",
        args: { p_booking_id: bookingId },
        referenceType: "booking",
        title: `Booking ${metadata.booking_number || bookingId} payment`,
      });
      return null;
    }
  }
}

/** Creates or upgrades the membership; the database records its transactions. */
async function handleMembership(
  adminClient: SupabaseClient,
  payment: Payment,
): Promise<string | null> {
  const { intent, userId, amount } = payment;
  const metadata = intent.metadata ?? {};
  const planId = metadata.plan_id;
  if (!planId) {
    return "missing plan metadata";
  }

  // A repeated webhook delivery must not create a second membership.
  const { data: existing } = await adminClient
    .from("user_memberships")
    .select("id")
    .eq("payment_intent_id", intent.id)
    .maybeSingle();
  if (existing) return null;

  const { data: plan, error: planError } = await adminClient
    .from("membership_plans")
    .select("*")
    .eq("id", planId)
    .maybeSingle();
  if (planError) throw new Error(planError.message);
  if (!plan) {
    await giveBack(adminClient, payment, {
      referenceType: "membership",
      title: `Membership: ${metadata.plan_name || "Plan"}`,
    });
    return null;
  }

  // An upgrade: the old membership becomes 'upgraded' and a new one is
  // inserted in one transaction, with the dates quoted when paying.
  const upgradeFrom = metadata.upgrade_from_membership_id;
  if (upgradeFrom) {
    const { error: upgradeError } = await adminClient.rpc(
      "upgrade_user_membership",
      {
        p_old_id: upgradeFrom,
        p_user_id: userId,
        p_plan_id: plan.id,
        p_amount: amount,
        p_start: metadata.new_start,
        p_end: metadata.new_end,
        p_payment_intent_id: intent.id,
      },
    );
    if (upgradeError) throw new Error(upgradeError.message);
    return null;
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
      payment_intent_id: intent.id,
    });

  if (membershipError && membershipError.code !== "23505") {
    throw new Error(membershipError.message);
  }
  return null;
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

  try {
    switch (event.type) {
      case "payment_intent.succeeded": {
        const skipped = await handleSucceeded(
          adminClient,
          event.data.object as Stripe.PaymentIntent,
        );
        if (skipped) return json({ received: true, skipped });
        break;
      }

      // payment_intent.payment_failed is ignored on purpose: a declined card can
      // be followed by another one on the same payment. What is never paid is
      // removed by the app when checkout is closed, or by the hourly job
      // delete_unpaid_checkouts().
      case "payment_intent.canceled": {
        const { metadata } = event.data.object as Stripe.PaymentIntent;
        if (metadata?.booking_id) {
          const { error } = await adminClient
            .from("bookings")
            .delete()
            .eq("id", metadata.booking_id)
            .eq("status", "PAYMENT_PENDING");
          if (error) throw new Error(error.message);
        }
        if (metadata?.promotion_id) {
          const { error } = await adminClient
            .from("promotion_orders")
            .delete()
            .eq("id", metadata.promotion_id);
          if (error) throw new Error(error.message);
        }
        break;
      }

      default:
        break;
    }
  } catch (err) {
    // Not 2xx: Stripe sends the event again.
    const message = err instanceof Error ? err.message : "Unexpected error";
    console.error(`stripe-webhook ${event.type} ${event.id}: ${message}`);
    return json({ error: message }, 500);
  }

  return json({ received: true });
});
