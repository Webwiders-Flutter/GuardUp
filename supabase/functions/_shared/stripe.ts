import Stripe from "https://esm.sh/stripe@17.5.0?target=denonext";

let _stripe: Stripe | null = null;

export function getStripe(): Stripe {
  if (_stripe) return _stripe;
  const secretKey = Deno.env.get("STRIPE_SECRET_KEY");
  if (!secretKey) {
    throw new Error("Missing STRIPE_SECRET_KEY environment variable");
  }
  _stripe = new Stripe(secretKey, {
    apiVersion: "2024-12-18.acacia",
  });
  return _stripe;
}

/**
 * Refunds a whole payment and returns the refund id. Safe to repeat: a payment
 * that was already refunded returns the refund it has.
 */
export async function refundPayment(paymentIntentId: string): Promise<string> {
  const stripe = getStripe();
  try {
    const refund = await stripe.refunds.create(
      { payment_intent: paymentIntentId },
      { idempotencyKey: `refund_${paymentIntentId}` },
    );
    return refund.id;
  } catch (err) {
    if ((err as { code?: string }).code !== "charge_already_refunded") throw err;
    const existing = await stripe.refunds.list({ payment_intent: paymentIntentId, limit: 1 });
    if (existing.data.length === 0) throw err;
    return existing.data[0].id;
  }
}
