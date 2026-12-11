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
