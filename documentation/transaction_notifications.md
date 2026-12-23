# Transaction notifications

Every row in `public.transactions` belongs to one user (`user_id`): the customer who paid, the guard or company who earned, or the admin who was credited or debited. Whenever a row is created, the database inserts a `public.notifications` row for that user, so each party hears about their own money, whoever created the transaction (stripe webhook, refund function, payout trigger, membership trigger). The existing push trigger on `notifications` then sends the push.

Migrations: `20261215000013_add_transaction_notification_type.sql` (the `TRANSACTION` value of `notification_type`) and `20261215000014_transaction_notifications.sql` (`notify_transaction()` and the trigger `trg_transactions_notify`, `AFTER INSERT OR UPDATE OF status`).

## What each party gets

Amounts show as `$12.50` (`usd`) or `EUR 12.50`.

| Reason | Type | Who | Title |
|---|---|---|---|
| `booking_payment` | debit | customer | Payment successful |
| `booking_refund` | credit | customer | Refund issued: "$X for booking N has been refunded to your original payment method. It may take 5-10 business days to appear in your account." (wording from `20261218000002_refund_notification_wording.sql`) |
| `booking_payout` | credit | guard / company | Booking earnings received |
| `booking_commission` | credit | admin | Commission earned |
| `booking_commission` | debit | admin | Membership discount absorbed |
| `membership_payment` | debit | customer | Membership purchased |
| `membership_payment` | credit | admin | Membership payment received (names the customer and plan) |
| `promotion_payment` | debit | company | Advertisement payment successful |
| `promotion_payment` | credit | admin | Advertisement fee received (names the company) |
| `promotion_refund` | credit | company | Advertisement refund |
| `registration_payment` | debit | guard / company | Registration fee paid |
| `registration_payment` | credit | admin | Registration fee received |
| `withdrawal` | debit | requester | Withdrawal request submitted (pending), Withdrawal approved (completed), Withdrawal rejected (rejected; with the reason). See `withdrawals.md` |
| anything else | credit / debit | owner | Amount credited / debited |

A `pending` or `failed` transaction is reported, whatever its reason (except a pending withdrawal, see the table), as "Transaction pending" / "Transaction failed". When a pending one is later settled (`status` updated), the owner is notified again.

A booking split therefore sends three: the customer's payment when they pay, then on completion the guard or company's earnings and the admin's commission (or the debit when the membership discount was more than the commission; nothing when it is exactly 0, because no transaction is written).

A payment that could not be applied and was refunded (see [payments.md](payments.md)) sends two: the charge and the refund. The refund of a registration fee or membership has the reason `other`, so it reads "Amount credited".

An advertisement payment refers to the ad (`reference_id` = `promotions.id`); before migration `20261223000004` it referred to the paying user.

## Notification data

`type = TRANSACTION`, and `data` carries `event` (`TRANSACTION_` plus the status in capitals, e.g. `TRANSACTION_COMPLETED`, `TRANSACTION_REJECTED`), `transaction_id`, `transaction_type`, `reason`, `amount`, `currency`, `reference_type`, `reference_id` and, for bookings, `booking_id`.

Tapping it: the mobile app opens the booking (`booking_id`) or the membership plans (`reference_type = membership`); the admin panel opens the booking panel or the transactions page. The category is Payment.

## Notes

- A notification failure never blocks the money: errors in the trigger are logged as warnings.
- Users with push turned off still get the in-app notification (the existing `is_push_notification_enabled` rule applies to the push only).
- Add a message for a new reason by adding a `WHEN` branch in `notify_transaction()`; it falls back to the generic text until then.
