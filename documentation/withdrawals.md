# Withdrawals

Guards and companies withdraw their wallet balance to one of their bank accounts. The admin accepts or rejects each request. Migrations `20261222000003` (enum values), `20261222000004` (table, functions, notifications), `20261222000005` (admin notification) and `20261222000006` (deduct on acceptance).

## Rules

- The amount is the **whole** wallet balance and cannot be edited.
- The balance must be at least `admin_settings.min_withdraw_amount`. `max_withdraw_amount` is not used: the whole balance is always withdrawn.
- One **pending** request per user, enforced by a partial unique index and by `request_withdrawal()`. `admin_settings.max_pending_withdraw_requests` is kept but hidden in the admin panel (`AppConstants.showMaxPendingWithdrawRequests = false`) and not used.
- Only `GUARD` and `COMPANY` accounts with status `ACTIVE` can request.
- Tapping Withdraw first checks for a pending request and shows the message; only then the minimum balance (both as snackbars, nothing is added to the balance card, which has a background image). The server checks the same things again, in the same order.

## Money

The balance is **not** reduced while a request is pending (migration `20261222000006`). One transaction per request, no refund row:

| Step | `transactions` row (`reason = withdrawal`, `reference_type = withdrawal`, `type = debit`) | Balance |
|---|---|---|
| Request submitted | created `pending` | unchanged, the amount still shows |
| Admin accepts | `completed` | the amount is deducted |
| Admin rejects | `rejected` + `rejection_reason` | unchanged |

`wallet_balance_for(user)` is the single balance calculation: completed booking credits minus completed booking debits, minus **completed** withdrawals. The apps read it with `get_my_wallet_balance()`.

## Data

`public.withdrawal_requests`: `request_number` (`WD000001`), `user_id`, `amount`, `status` (`pending` / `completed` / `rejected`), `rejection_reason` (required when rejected), `transaction_id`, a **copy** of the bank account chosen (`account_holder`, `bank_name`, `branch`, `ifsc_code`, `account_number`; the saved account can change or be deleted later), `processed_by`, `processed_at`.

Row level security: a user reads their own requests, and staff with `WITHDRAWALS/READ` read all of them (migration `20261223000001`; they already got the same rows from `list_withdrawal_requests`). Nobody writes directly.

| Function | Who | What |
|---|---|---|
| `request_withdrawal(bank_account_id)` | the guard / company | checks the rules, creates the debit transaction and the request, returns the id |
| `process_withdrawal(request_id, approve, reason)` | `WITHDRAWALS/UPDATE` | accept, or reject with a reason; only a pending request |
| `list_withdrawal_requests(search, status, from, to, limit, offset)` | `WITHDRAWALS/READ` | `{ total, items }` with the user's details; search matches request number or id, name, email, phone |

Errors use `P0001` for the messages the apps show as written (the apps replace the text of `23505`). The pending-request message is: "You already have a pending withdrawal request. Please wait until your existing request is processed before submitting another withdrawal request."

## Notifications

`notify_transaction()` (see `transaction_notifications.md`) sends, as a `TRANSACTION` notification:

| Transaction status | Title |
|---|---|
| `pending` | Withdrawal request submitted |
| `completed` | Withdrawal approved |
| `rejected` | Withdrawal rejected, with the reason |

### Admin notification

Migration `20261222000005`: a new request notifies the super admin and every active sub-admin whose role has `WITHDRAWALS/READ` ("New withdrawal request: <name> (<role>) requested a withdrawal of $X."). It is a `TRANSACTION` notification with `data.event = WITHDRAWAL_REQUESTED` and `data.route = /withdrawals`, so tapping it, or its push, opens the Withdrawals page.

## Mobile app (`features/payments`)

- Wallet: tapping Withdraw checks for a pending request, then the minimum balance (snackbar messages), then opens `WithdrawMoneySheet` (locked amount, choose or add a bank account, Submit). `WithdrawalRequestCubit` submits; the server's message is shown on failure.
- `WithdrawalHistoryScreen` (`/withdrawal-history`, opened from the Profile menu for guards and companies): amount, bank account, date, status, rejection reason.
- Transaction cards show the rejection reason of a rejected withdrawal.

## Admin panel (`features/withdrawals`)

Withdrawals page (`/withdrawals`, `?status=pending` preselects a chip) under Operations, gated by the `WITHDRAWALS` permission (READ opens it, UPDATE accepts and rejects). Status chips, search by user or request number/id. The bank account number is shown in full and copyable, because the admin pays it by hand.

The **Transactions** page has a **Rejected** filter chip and shows the rejection reason under the status. Ask GuardUp answers about withdrawals and wallet balances (`list_withdrawals`, `get_withdrawal_stats`, `get_wallet_balances`), without bank details. `assistant_wallets()` repeats the formula of `wallet_balance_for()`: change both together.

The dashboard's **Transactions** card (`DashboardStatsRepository.getTransactionStats`) sums only `completed` transactions, for every reason. Pending and rejected withdrawals are not counted, so the card has no status filter.
