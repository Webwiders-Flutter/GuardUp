import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

import { corsHeaders, json } from "../_shared/http.ts";
import { getStripe } from "../_shared/stripe.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return json({ error: "Missing Authorization header" }, 401);
  }
  const token = authHeader.slice(7).trim();

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const adminClient = createClient(supabaseUrl, serviceKey);

  const { data: userData, error: userError } = await adminClient.auth.getUser(token);
  if (userError || !userData.user) {
    return json({ error: "Unauthorized" }, 401);
  }
  const user = userData.user;

  const body = await req.json().catch(() => null);
  const referenceType = typeof body?.referenceType === "string"
    ? body.referenceType.trim().toLowerCase()
    : "booking";
  const bookingId = typeof body?.bookingId === "string" ? body.bookingId.trim() : "";

  let amount = 0;
  let metadata: Record<string, string> = {
    user_id: user.id,
    reference_type: referenceType,
  };

  if (referenceType === "registration") {
    const { data: dbUser, error: dbUserError } = await adminClient
      .from("users")
      .select("id, role, status")
      .eq("id", user.id)
      .maybeSingle();

    if (dbUserError) return json({ error: dbUserError.message }, 500);
    if (!dbUser) return json({ error: "User profile not found" }, 404);
    if (dbUser.role !== "GUARD" && dbUser.role !== "COMPANY") {
      return json({ error: "Registration fee is only for guards and companies" }, 400);
    }

    const { data: settings, error: settingsError } = await adminClient
      .from("admin_settings")
      .select("bodyguard_fee, company_fee")
      .limit(1)
      .maybeSingle();

    if (settingsError) return json({ error: settingsError.message }, 500);

    amount = Number(
      dbUser.role === "COMPANY"
        ? (settings?.company_fee ?? 0)
        : (settings?.bodyguard_fee ?? 0),
    );
    metadata = {
      ...metadata,
      role: dbUser.role,
    };
  } else if (referenceType === "promotion") {
    const { data: dbUser, error: dbUserError } = await adminClient
      .from("users")
      .select("id, role")
      .eq("id", user.id)
      .maybeSingle();

    if (dbUserError) return json({ error: dbUserError.message }, 500);
    if (!dbUser) return json({ error: "User profile not found" }, 404);
    if (dbUser.role !== "COMPANY") {
      return json({ error: "Only companies can pay for promotions" }, 403);
    }

    const { data: settings, error: settingsError } = await adminClient
      .from("admin_settings")
      .select("ad_fee")
      .limit(1)
      .maybeSingle();

    if (settingsError) return json({ error: settingsError.message }, 500);

    amount = Number(settings?.ad_fee ?? 0);
    metadata = {
      ...metadata,
      reference_type: "promotion",
    };
  } else {
    if (!bookingId) {
      return json({ error: "bookingId is required" }, 400);
    }

    const { data: booking, error: bookingError } = await adminClient
      .from("bookings")
      .select("id, customer_id, status, total_amount, booking_number")
      .eq("id", bookingId)
      .maybeSingle();

    if (bookingError) return json({ error: bookingError.message }, 500);
    if (!booking) return json({ error: "Booking not found" }, 404);
    if (booking.customer_id !== user.id) return json({ error: "Forbidden" }, 403);
    if (booking.status !== "PAYMENT_PENDING") {
      return json({ error: "Booking is not awaiting payment" }, 400);
    }

    amount = Number(booking.total_amount);
    metadata = {
      ...metadata,
      booking_id: booking.id,
      booking_number: booking.booking_number ?? "",
      reference_type: "booking",
    };
  }

  const amountCents = Math.round(amount * 100);
  if (!Number.isFinite(amountCents) || amountCents <= 0) {
    return json({ error: "Invalid payment amount" }, 400);
  }

  const stripe = getStripe();
  const currency = (Deno.env.get("STRIPE_CURRENCY") ?? "usd").toLowerCase();

  // Reuse or create a Stripe Customer for this Supabase user.
  let customerId: string | undefined;
  if (user.email) {
    const existing = await stripe.customers.list({ email: user.email, limit: 1 });
    customerId = existing.data[0]?.id;
  }
  if (!customerId) {
    const created = await stripe.customers.create({
      email: user.email ?? undefined,
      metadata: { supabase_user_id: user.id },
    });
    customerId = created.id;
  }

  const ephemeralKey = await stripe.ephemeralKeys.create(
    { customer: customerId },
    { apiVersion: "2024-12-18.acacia" },
  );

  const paymentIntent = await stripe.paymentIntents.create({
    amount: amountCents,
    currency,
    customer: customerId,
    automatic_payment_methods: { enabled: true },
    metadata,
  });

  return json({
    clientSecret: paymentIntent.client_secret,
    paymentIntentId: paymentIntent.id,
    ephemeralKey: ephemeralKey.secret,
    customerId,
    amount,
    currency,
  });
});
