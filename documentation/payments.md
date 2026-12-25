# Payments

Only the server confirms a payment. The app opens the Stripe payment sheet and then waits; it never writes "paid" anywhere, and the database refuses it if it tries.

## Flow

1. The app calls the `create-payment-intent` Edge Function (`PaymentService` → `StripePaymentGateway`, see [Gateways in the app](#gateways-in-the-app)). It checks who is paying and what for, sets the price itself (for a booking, see [Price of a booking](#price-of-a-booking)) and returns the payment for the Stripe sheet.
2. The user pays in the Stripe sheet.
3. Stripe calls `stripe-webhook` (`payment_intent.succeeded`). It calls one database function, which applies the payment **and** records its transactions together.
4. The app looks for the result up to 10 times, one second apart (`waitForRecord`, `core/utils/callback/wait_for_record.dart`). If the server is slower, the payment still stands: the app shows success and the result appears a moment later.

| Payment | Before paying | Applied by | Result |
|---|---|---|---|
| Booking | `bookings` row, `PAYMENT_PENDING` | `complete_booking_payment` | `PENDING`; the provider is notified. Debit for the customer. |
| Registration fee | Account `INCOMPLETE` | `complete_registration_payment` | `PENDING_APPROVAL`. Debit for the payer, credit for the admin. |
| Advertisement | `promotion_orders` row | `complete_promotion_payment` | A live `promotions` row with the same id. Debit for the company, credit for the admin. |
| Membership | Nothing | `user_memberships` insert or `upgrade_user_membership` (see [membership_plans.md](membership_plans.md)) | The membership. Debit for the customer, credit for the admin. |

Migrations: `20261223000004_server_confirmed_payments.sql`, `20261223000005_server_checked_booking_price.sql`.

## Price of a booking

The app calculates the price to show it and stores it with the booking. Before charging, `create-payment-intent` calls `price_booking(booking_id)`, which calculates it again from the database: each guard's `hourly_rate`, their working hours inside the booked times, the customer's membership discount, and the tax and commission in `admin_settings`.

- **Same total** (a cent of rounding is allowed): the server's own amounts, hours and `billing_windows` are stored, `priced_at` is set and that total is charged. Guards are therefore never paid from a subtotal the app sent.
- **Different total:** nothing is charged and the app shows "The price of this booking has changed. Please search again to see the new price." It happens when a rate, a schedule or a setting changed while the customer was booking.
- Once `priced_at` is set, the customer cannot add times to the booking.

`guard_billing_windows` mirrors `BookingHours.of` and `membership_discount_for` mirrors `UserMembershipX.discountFor` in the app. **Change both sides together**, or bookings are refused.

## When something goes wrong

- **Declined card:** nothing is changed. The Stripe sheet stays open and the user can try another card for the same payment.
- **Checkout closed:** the app deletes the unpaid booking, or the uploaded banner of the ad.
- **App closed during checkout:** if it was paid, the webhook finishes it without the app. If not, the job `delete_unpaid_checkouts_hourly` removes unpaid bookings and `promotion_orders` rows after 24 hours.
- **Same event delivered twice:** ignored. The payment is recognised by its debit in `transactions` (`gateway` + `gateway_id`).
- **Paid, but it cannot be applied:** refunded in full, automatically. This happens when the booking was deleted or already paid, the registration fee was already paid, another ad took the dates meanwhile, or the membership plan was deleted. The payer gets two transactions, the charge and the refund, both without a `reference_id`. The admin gets none.
- **Any error in the webhook:** it answers 500 and Stripe sends the event again later.

## Amounts of 0

A transaction of 0 is never saved. The trigger `trg_transactions_skip_zero` (migration `20261225000000_skip_zero_transactions.sql`) leaves the row out without an error, for every kind of payment, payout, commission and refund, and no notification is sent. What it belongs to is still saved. A negative amount is an error.

## What the database refuses from the app

| Table | Refused |
|---|---|
| `bookings` (`guard_booking_payment()`) | Inserting with any status but `PAYMENT_PENDING`. Any status change except `PENDING` → `CONFIRMED` / `REJECTED` / `CANCELLED` and `CONFIRMED` → `CANCELLED`. Changing the price or the parties. |
| `booking_slots` (`guard_booking_slot_insert()`) | Adding times once the price is checked or the booking is paid. |
| `users` (`guard_user_status_and_role()`) | `INCOMPLETE` → `PENDING_APPROVAL`. A rejected account can still resubmit itself. |
| `promotions` (`set_promotion_terms()`) | Inserting an ad while `ad_fee` is above 0. |

Admins with the matching permission, the service role and `SECURITY DEFINER` functions are not limited.

**No fee set (0):** a guard or company is submitted by the RPC `submit_free_registration()`, which checks that the fee really is 0. A company inserts its ad directly.

## Gateways in the app

Blocs pay through `PaymentService` and never know which gateway is used. Files: `guardup/lib/features/payments/data/services/`.

| Class | Role |
|---|---|
| `PaymentRequest` | What is paid for: `RegistrationPayment`, `PromotionPayment`, `BookingPayment` or `MembershipPayment`. Carries ids, never an amount. |
| `PaymentGateway` | The contract: `name`, `pay(request)` and `priceLabel(request)`. |
| `StripePaymentGateway` | The only gateway today. |
| `PaymentService` | Sends each kind of payment to its gateway. |
| `PaymentResult` | `paid` (with the gateway's payment id) or `cancelled`. A failure is an `ApiException`. |

Which gateway takes which payment is set in one place, `payments.di.dart`:

```dart
PaymentService(
  registration: stripe,
  promotion: stripe,
  booking: stripe,
  membership: stripe,
);
```

`priceLabel` is for gateways with their own prices, such as the app stores. Stripe returns `null`, and the app shows GuardUp's price. Only the registration fee screen reads it so far.

### What can use in-app purchase

| Payment | In-app purchase |
|---|---|
| Registration fee | Yes, one product for guards and one for companies. |
| Advertisement | Only once ads are sold in fixed packs; a store product has a fixed price. |
| Booking | No. Each booking has its own price, for a service in the real world. |
| Membership | No. The price of an upgrade differs per user. |

### Adding a gateway

1. **App:** write a class that implements `PaymentGateway` and pass it to `PaymentService` for the payments it takes.
2. **Server:** check the payment with the gateway, then call the matching `complete_*_payment` function with its `p_gateway` and `p_gateway_id`. It returns `completed`, `already_recorded` or `refund`. On `refund`, give the money back and then call `record_refunded_payment`. Apple does not let us refund a purchase; the user has to ask Apple. An ad needs its `promotion_orders` row first.
3. **Registration fee:** the receipt still shows the admin's fee as the amount. Use the gateway's own amount when it sets the price.
4. **Membership:** the app finds a new membership by `user_memberships.payment_intent_id`, which is a Stripe id.

## Deploying

Deploy `create-payment-intent` and `stripe-webhook` first, push the migrations right after, then ship the app. In between, a new booking or ad is refused before it is charged, and Stripe repeats the events the webhook could not handle.

App versions from before this change:

- cannot buy an ad: it is refused before it is charged;
- can show an error after the registration fee is paid, although the account is submitted;
- show an error when an unpaid account opens the documents step again without choosing a new file.

## Limits

- Two memberships bought at the same moment on two devices are both created.
