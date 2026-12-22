# Withdrawal settings

The admin sets the limits for withdrawal requests.

## Data

`public.admin_settings` (migration `20261215000002_add_withdrawal_settings_to_admin_settings.sql`):

| Column | Type | Meaning |
|---|---|---|
| `min_withdraw_amount` | `NUMERIC(12,2)`, default `10` | Smallest amount one request can ask for. |
| `max_withdraw_amount` | `NUMERIC(12,2)`, default `5000` | Largest amount one request can ask for. |
| `max_pending_withdraw_requests` | `INTEGER`, default `1` | Requests one user can have open (not yet paid or rejected) at once. |

Check constraints: `min >= 0`, `max >= min`, open requests `>= 1`.

## Where it is set

Admin panel → Settings → Withdrawals (and the Withdrawals card on the Overview).

> Requests are built now: see [withdrawals.md](withdrawals.md). The amount is always the whole balance, so `max_withdraw_amount` and `max_pending_withdraw_requests` are not used (one pending request per user is fixed). The minimum is enforced in the app and in `request_withdrawal()`.

## Where it applies

Both apps carry the values in `AdminSettingsModel` (`minWithdrawAmount`, `maxWithdrawAmount`, `maxPendingWithdrawRequests`).

The wallet's withdraw sheet is still a prototype and there is no withdrawal request table yet, so nothing enforces these limits today. When requests are built, validate the amount in the app and in the database function that creates the request, and count the user's open requests against `max_pending_withdraw_requests`.
