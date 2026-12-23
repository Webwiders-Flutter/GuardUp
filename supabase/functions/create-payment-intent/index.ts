import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

import { corsHeaders, json } from "../_shared/http.ts";
import { getStripe } from "../_shared/stripe.ts";

const DAY_MS = 24 * 60 * 60 * 1000;
/** Matches `set_promotion_terms()`. */
const MAX_AD_DAYS = 90;

/** A `YYYY-MM-DD` date as UTC milliseconds, or null. */
function parseDate(value: unknown): number | null {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  const time = Date.parse(`${value}T00:00:00Z`);
  return Number.isNaN(time) ? null : time;
}

/** Today's `YYYY-MM-DD` on the clock of an IANA zone ('Asia/Kolkata' if unknown). */
function todayIn(timeZone: string | null | undefined): string {
  const format = (zone: string) =>
    new Intl.DateTimeFormat("en-CA", {
      timeZone: zone,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    }).format(new Date());
  try {
    return format(timeZone || "Asia/Kolkata");
  } catch {
    return format("Asia/Kolkata");
  }
}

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
  // The ad being bought; stripe-webhook publishes it once it is paid.
  let promotionOrder: Record<string, unknown> | null = null;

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
    if (dbUser.status !== "INCOMPLETE") {
      return json({ error: "Your registration was already submitted" }, 409);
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
      .select("id, role, status")
      .eq("id", user.id)
      .maybeSingle();

    if (dbUserError) return json({ error: dbUserError.message }, 500);
    if (!dbUser) return json({ error: "User profile not found" }, 404);
    if (dbUser.role !== "COMPANY" || dbUser.status !== "ACTIVE") {
      return json({ error: "Only active companies can pay for promotions" }, 403);
    }

    const optionalText = (value: unknown) =>
      typeof value === "string" && value.trim() ? value.trim() : null;
    const title = optionalText(body?.title);
    // Older app versions send no title and create the ad themselves, which the
    // database refuses: stop them before charging.
    if (!title) {
      return json({ error: "Please update the app to publish an advertisement" }, 400);
    }

    // The same run dates the advertisement is then saved with; both inclusive.
    const startDate = parseDate(body?.start_date);
    const endDate = parseDate(body?.end_date);
    if (startDate === null || endDate === null) {
      return json({ error: "start_date and end_date are required" }, 400);
    }
    const days = (endDate - startDate) / DAY_MS + 1;
    if (days < 1 || days > MAX_AD_DAYS) {
      return json({ error: "Invalid advertisement dates" }, 400);
    }

    // Refused before charging: the database would reject the saved row.
    const { data: company, error: companyError } = await adminClient
      .from("companies")
      .select("id, timezone")
      .eq("user_id", user.id)
      .maybeSingle();

    if (companyError) return json({ error: companyError.message }, 500);
    if (!company) return json({ error: "Company profile not found" }, 404);

    // Run dates are days on the company's clock (companies.timezone).
    if (startDate < parseDate(todayIn(company.timezone))!) {
      return json({ error: "Invalid advertisement dates" }, 400);
    }

    const { data: overlapping, error: overlapError } = await adminClient
      .from("promotions")
      .select("id")
      .eq("company_id", company.id)
      .lte("start_date", body.end_date)
      .gte("end_date", body.start_date)
      .limit(1);

    if (overlapError) return json({ error: overlapError.message }, 500);
    if (overlapping.length > 0) {
      return json({ error: "Another advertisement already runs on some of these dates." }, 409);
    }

    const { data: settings, error: settingsError } = await adminClient
      .from("admin_settings")
      .select("ad_fee")
      .limit(1)
      .maybeSingle();

    if (settingsError) return json({ error: settingsError.message }, 500);

    // `ad_fee` is the price of one day.
    amount = Number(settings?.ad_fee ?? 0) * days;
    metadata = {
      ...metadata,
      reference_type: "promotion",
      promotion_id: crypto.randomUUID(),
    };
    promotionOrder = {
      id: metadata.promotion_id,
      company_id: company.id,
      title,
      description: optionalText(body?.description),
      banner_url: optionalText(body?.banner_url),
      start_date: body.start_date,
      end_date: body.end_date,
      amount,
    };
  } else if (referenceType === "membership") {
    const planId = typeof body?.planId === "string" ? body.planId.trim() : "";
    if (!planId) return json({ error: "planId is required" }, 400);

    const { data: dbUser, error: dbUserError } = await adminClient
      .from("users")
      .select("id, role")
      .eq("id", user.id)
      .maybeSingle();

    if (dbUserError) return json({ error: dbUserError.message }, 500);
    if (!dbUser) return json({ error: "User profile not found" }, 404);
    if (dbUser.role !== "CUSTOMER") {
      return json({ error: "Only customers can buy a membership" }, 403);
    }

    const { data: plan, error: planError } = await adminClient
      .from("membership_plans")
      .select("id, name, price_per_month, is_active")
      .eq("id", planId)
      .maybeSingle();

    if (planError) return json({ error: planError.message }, 500);
    if (!plan || !plan.is_active) {
      return json({ error: "This membership plan is not available" }, 404);
    }

    // One membership at a time. With a current one, the only purchase allowed
    // is an upgrade to a plan that costs more; the database prices it.
    // Memberships are whole days on the UTC clock; the end date is inclusive.
    const today = new Date().toISOString().slice(0, 10);
    const { data: current, error: currentError } = await adminClient
      .from("user_memberships")
      .select("id")
      .eq("user_id", user.id)
      .eq("status", "paid")
      .lte("start_date", today)
      .gte("end_date", today)
      .limit(1);

    if (currentError) return json({ error: currentError.message }, 500);

    if (current.length > 0) {
      const { data: quotes, error: quoteError } = await adminClient.rpc(
        "membership_upgrade_quote",
        { p_user_id: user.id, p_plan_id: plan.id },
      );
      if (quoteError) return json({ error: quoteError.message }, 500);
      const quote = Array.isArray(quotes) ? quotes[0] : null;
      if (!quote) {
        return json({
          error: "Choose a plan that costs more than your current plan to upgrade",
        }, 409);
      }

      amount = Number(quote.charge);
      metadata = {
        ...metadata,
        reference_type: "membership",
        plan_id: plan.id,
        plan_name: plan.name,
        // The webhook applies exactly what was quoted here.
        upgrade_from_membership_id: quote.membership_id,
        new_start: quote.new_start,
        new_end: quote.new_end,
      };
    } else {
      // Bought monthly; the yearly price is no longer offered.
      amount = Number(plan.price_per_month);
      metadata = {
        ...metadata,
        reference_type: "membership",
        plan_id: plan.id,
        plan_name: plan.name,
      };
    }
  } else {
    if (!bookingId) {
      return json({ error: "bookingId is required" }, 400);
    }

    const { data: booking, error: bookingError } = await adminClient
      .from("bookings")
      .select("id, customer_id, status, booking_number")
      .eq("id", bookingId)
      .maybeSingle();

    if (bookingError) return json({ error: bookingError.message }, 500);
    if (!booking) return json({ error: "Booking not found" }, 404);
    if (booking.customer_id !== user.id) return json({ error: "Forbidden" }, 403);
    if (booking.status !== "PAYMENT_PENDING") {
      return json({ error: "Booking is not awaiting payment" }, 400);
    }

    // The database calculates the price again; the app's own is only compared.
    const { data: total, error: priceError } = await adminClient.rpc("price_booking", {
      p_booking_id: booking.id,
    });
    if (priceError) return json({ error: priceError.message }, 500);
    if (total === null) {
      return json({
        error: "The price of this booking has changed. Please search again to see the new price.",
      }, 409);
    }

    amount = Number(total);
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

  if (promotionOrder) {
    const { error: orderError } = await adminClient
      .from("promotion_orders")
      .insert(promotionOrder);
    if (orderError) return json({ error: orderError.message }, 500);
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
    // Only for an ad: the id it will have once it is published.
    promotionId: metadata.promotion_id,
  });
});
