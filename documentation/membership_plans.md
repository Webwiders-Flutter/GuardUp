# 🎖️ GuardUp – Membership Plans

Customer membership tiers (e.g. *Silver Shield*, *Gold Sentinel*, *Platinum Elite*).
A customer buys a plan monthly (the admin panel no longer edits the yearly price) and gets a
discount on every booking while the plan is active.

This doc covers the plan catalogue that admins manage, buying and upgrading a plan,
and expiry. A plan does not renew by itself: the customer buys it again. How the
discount is applied to a booking is in [bookings.md](bookings.md#pricing--payouts).

---

## 1. The Table: `public.membership_plans`

Migration: `supabase/migrations/20261118000008_create_membership_plans_table.sql`

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` | Primary key. |
| `name` | `text` | Required, not blank. **Unique, ignoring case and surrounding spaces.** |
| `description` | `text[]` | List of benefits, one per line, shown as bullets on the plan card. Defaults to `{}`. |
| `price_per_month` | `numeric(12,2)` | Required, `>= 0`. |
| `price_per_year` | `numeric(12,2)` | Optional. `NULL` means the plan is monthly only. `>= 0`. |
| `discount` | `numeric(12,2)` | Booking discount value. `>= 0`, default `0` (no discount). |
| `discount_type` | `membership_discount_type` | `PERCENTAGE` or `FLAT`. Default `PERCENTAGE`. |
| `discount_upto` | `numeric(12,2)` | Optional cap on the discount amount per booking. `> 0`. **Only allowed for `PERCENTAGE`.** |
| `is_popular` | `boolean` | Highlights the plan as "Most popular" in the app. Default `false`. |
| `is_active` | `boolean` | Whether customers can see / buy the plan. Default `true`. |
| `display_order` | `integer` | Tier order (ascending). Set by the admin panel, can be `0` or negative. New plans go first: first plan's order − `AppConstants.sortOrderGap` (1000). Drag-to-reorder keeps the 1000 gaps. |
| `created_at`, `updated_at` | `timestamptz` | `updated_at` is bumped by a trigger on every update. |

### Default plans (seed)

Migration: `supabase/migrations/20261118000009_seed_membership_plans.sql`

| Plan | Monthly | Yearly | Discount | Popular | Order |
|---|---|---|---|---|---|
| Silver Shield | $499 | $4,999 | 10%, up to $500 | | 1000 |
| Gold Sentinel | $999 | $9,999 | 20%, up to $1,500 | ⭐ | 2000 |
| Platinum Elite | $1,999 | $19,999 | 30%, no cap | | 3000 |

Safe to re-run: a plan whose name already exists (ignoring case and spaces) is skipped,
so edits made by an admin are never overwritten.

### Discount rules (enforced by check constraints)

| `discount_type` | `discount` means | `discount` range | `discount_upto` |
|---|---|---|---|
| `PERCENTAGE` | % of the booking total | `0`–`100` | Optional max amount off per booking |
| `FLAT` | Fixed amount off the booking total | `>= 0` | Must be `NULL` |

Example: `discount = 20`, `PERCENTAGE`, `discount_upto = 500`.
A $1,000 booking gets $200 off; a $5,000 booking gets $500 off (not $1,000).

The admin form clears `discount_upto` automatically when the type is `FLAT`
(see `MembershipPlanRequest.toJson`).

### Trigger

| Trigger | When | What |
|---|---|---|
| `set_membership_plans_updated_at` | Before update | Sets `updated_at = now()`. |

### Purchased memberships: `public.user_memberships`

Migration: `supabase/migrations/20261215000005_create_user_memberships_table.sql`

One row per membership a user bought.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` | Primary key. |
| `user_id` | `uuid` | `public.users(id)`, `ON DELETE CASCADE`. |
| `plan_id` | `uuid`, nullable | `membership_plans(id)`, `ON DELETE SET NULL`: deleting a plan keeps the purchase. |
| `amount` | `numeric(12,2)` | What the user paid. `>= 0`. |
| `start_date`, `end_date` | `date` | The days covered, on the **UTC** clock; no time of day. `end_date` is the **last day, inclusive**. `end_date >= start_date`. |
| `plan_snapshot` | `jsonb` | Copy of the plan row at purchase time. Read the discount from here, not from the live plan. |
| `created_at`, `updated_at` | `timestamptz` | `updated_at` is bumped by a trigger. |

RLS: a user can read their own rows; admins have full access. There is no client write
policy: rows are created by trusted server code (the payment flow) using the service role.

---

## 2. Who Can Read / Write (RLS)

| Caller | Read | Create / update / delete |
|---|---|---|
| Anyone (mobile app, logged in or not) | Only plans with `is_active = true` | ❌ |
| Admin (`public.is_admin()`) | All plans, including inactive | ✅ |

---

## 3. Admin Panel

Sidebar: **Platform → Membership Plans** (`/membership-plans`).

Code lives in `guardup_admin/lib/features/membership/`:

| File | Purpose |
|---|---|
| `data/enums/discount_type.enum.dart` | `DiscountType` (`percentage`, `flat`) with labels and icons. |
| `data/models/membership_plan.model.dart` | Freezed `MembershipPlan` + helpers (`discountLabel`, `yearlySavings`, `yearlySavingsPercent`). |
| `data/models/membership_plan_request.model.dart` | Create / update payload. |
| `data/repositories/membership_plan.repository.dart` | Extends `BaseSupabaseRepository`. Searches by `name` only (`description` is an array). |
| `presentation/controllers/membership_plan.controller.dart` | List state: pagination, search, active filter, reorder, toggle active, delete. |
| `presentation/screens/membership_plan_management.screen.dart` | Table (no yearly column): drag to reorder, filter Active / Inactive, bulk delete, row tap opens details. |
| `presentation/screens/membership_plan.form.dart` | Side-panel form for add / edit (no yearly price field; `price_per_year` is left untouched). |
| `presentation/screens/membership_plan_details.screen.dart` | Details page at `/membership-plans/detail/:id`, with edit / activate / delete. |

### Buying a plan (mobile app)

A customer buys a plan for one month at `price_per_month`:

1. The app (`MembershipPlansBloc`, event `MembershipPlanPurchaseRequested`) calls the `create-payment-intent` edge function with `referenceType: 'membership'` and `planId` (`PaymentService.pay(MembershipPayment(planId))`). The function refuses non-customers, inactive plans and users who already have an active membership, and prices the plan itself.
2. The customer pays in the Stripe payment sheet.
3. `stripe-webhook` (`payment_intent.succeeded`, `reference_type = membership`) inserts a `user_memberships` row: `start_date` = today (UTC), `end_date` = today + 1 month − 1 day (bought 16 Dec: 16 Dec .. 15 Jan; a day past the end of the month clamps), `plan_snapshot` = the plan row, `payment_intent_id` = the PaymentIntent. A repeated delivery is ignored (unique `payment_intent_id`). If the plan was deleted meanwhile, the payment is refunded (see [payments.md](payments.md)).
4. The trigger `on_user_membership_created` (`20261215000006_user_membership_purchase_transactions.sql`) records two completed transactions with reason `membership_payment` and reference type `membership`: a **debit** for the buyer and a **credit** for the first admin account. The credit counts in `get_admin_total_earnings()`. Nothing is recorded when `amount` is 0.
5. The app polls for the row by `payment_intent_id` (up to 10 × 1 s), then reloads the profile so `currentMembership` is set. If the row is not there yet, the payment still stands and the app says the membership will show up shortly.

Memberships cannot be created by the client (no insert policy); only the webhook (service role) or an admin can.

**Expiry reminders:** the daily pg_cron job `membership_expiry_daily_notifications` (09:00 UTC, migration `20261215000008_membership_expiry_notifications.sql`, function `notify_expiring_and_expired_memberships()`) uses the same window as documents, `admin_settings.remind_expiry_before`. Every day from that many days before the end date it sends a `MEMBERSHIP_EXPIRY` notification ("expires in N days", then "expires today"), and one "expired" notification the day after. One per membership per day; skipped if the user already renewed or the account is blocked / deleted. Tapping it opens the Membership Plans screen.

### Upgrading to a higher plan

A customer with a current membership can only buy a plan with a higher `price_per_month`; the plan card then shows "Pay $X today" and the button says "Upgrade your plan".

- **Status.** `user_memberships.status` is `paid` (usable within its dates), `upgraded` (replaced by a higher plan; `replaced_by` points to the new row) or `refunded`. A membership is *current* only if `status = 'paid'` and it has started and not ended (`start_date <= today <= end_date`, today in UTC). The app profile query, the admin user details, `create-payment-intent` and the expiry reminders all use this. An unknown value in the apps counts as not usable.
- **Price.** `membership_upgrade_quote(user, plan)` (service role) and `get_membership_upgrade_quotes()` (the app) price it in one place. Inside it, the line `v_remaining_days := 0;` is the switch: with 0 the upgrade costs the full new price and the new row starts now and ends one month later. Comment it and use the commented line below it to credit the unused days instead: `credit = old plan price x remaining days / days in the period`, `charge = new price - credit`, and the new row keeps the old row's start and end dates.
- **Payment.** `create-payment-intent` prices the upgrade with the quote and puts `upgrade_from_membership_id`, `new_start` and `new_end` in the payment metadata. `stripe-webhook` then calls `upgrade_user_membership(...)`, which in one transaction marks the old row `upgraded` and inserts the new `paid` row (`amount` = what this payment charged). The insert trigger records the buyer's debit and the admin's credit as for any purchase. If the old membership expired or was already replaced while the customer paid, a fresh month from now is created instead and a warning is logged.
- **Payment summary.** Before the Stripe payment sheet opens, a "Payment summary" bottom sheet (`MembershipPaymentSummary`) shows the plan, its booking discount, the plan price, the credit for the days left (only when `remaining_days` and the credit are above 0), the validity dates and the total. "Confirm & Pay" then starts the payment.
- **While the switch is 0**, an upgrade forfeits the days left on the current plan.

**User details:** `UserMembershipSection` (`features/users/presentation/widgets/user_membership.section.dart`) shows the user's current membership (plan name and discount from `plan_snapshot`, amount paid, start and end dates). The current one is the row with `start_date <= today <= end_date` (UTC) that ends last; the section is hidden if there is none.

**Mobile app:** `UserRepository.getProfile` embeds the user's current membership as `current_membership` (`user_memberships` rows with `end_date >= today` (UTC), latest end first, limit 1) into `UserModel.currentMembership` (`UserMembershipModel`). `AuthState.activeMembership` exposes it. On the Membership Plans screen the active plan's card shows a green `ACTIVE PLAN` badge (instead of `MOST POPULAR`) and `Valid till <date>`; a card that is not an upgrade is dimmed (`AppOpacity.disabled`) and cannot be selected.

**Deleting vs deactivating:** deactivating hides a plan from customers but keeps it.
Prefer deactivating. Deleting a plan customers have bought keeps their memberships:
`user_memberships.plan_id` becomes `NULL` and `plan_snapshot` still holds the plan.

## Dates, not moments

Memberships are whole days on the UTC clock (migration `20261215000012_membership_dates_are_days.sql`). Existing rows were converted to the UTC date their old timestamps fell on, so nobody loses the last day. The quote (`membership_upgrade_quote`, `get_membership_upgrade_quotes`) and `upgrade_user_membership` take and return `date`s; with the switch at 0 an upgrade restarts today. The expiry reminders compare dates: "expires today" means the membership is still usable until the end of that UTC day. The apps filter with `DateTime.utcYyyyMMdd`. A customer far from UTC sees a membership change over at the UTC midnight, not their own.
