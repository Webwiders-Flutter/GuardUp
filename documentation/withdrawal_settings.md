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

## Where it applies

Both apps carry the values in `AdminSettingsModel` (`minWithdrawAmount`, `maxWithdrawAmount`, `maxPendingWithdrawRequests`). The flow itself is described in [withdrawals.md](withdrawals.md).

| Setting | Used? |
|---|---|
| `min_withdraw_amount` | Yes: checked in the app and again in `request_withdrawal()`. |
| `max_withdraw_amount` | No: a request is always for the whole balance. |
| `max_pending_withdraw_requests` | No: one pending request per user is fixed by the database. The field is hidden in the admin panel (`AppConstants.showMaxPendingWithdrawRequests`). |
