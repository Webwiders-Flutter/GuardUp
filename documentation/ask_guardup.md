# Ask GuardUp (admin assistant)

An AI chat in the admin panel that looks things up and points the admin to the right page. It is **read-only**: it never approves, rejects, blocks, edits or deletes. The admin does that on the pages it opens.

**Not released yet:** while `AppConstants.isPrereleased` is `true`, the top-bar button, the menu search entry and **Settings → Ask GuardUp** are shown only in debug builds. The `/ask-guardup` URL works in every build, for signed-in admins. To release it, set the flag to `false` (`core/constants/app_constants.dart`) and build again.

## How a question is answered

The `ask-guardup` Edge Function tries three things in order:

1. **Preset answer** (`_shared/assistant/intents.ts`): no Gemini call, no key needed.
2. **Gemini** (`gemini.ts`), with the tools below, when no preset understands the question.
3. **Default message** with a warning card saying why: no API key, key rejected, model not found, prepaid credits used up, quota reached, Gemini did not respond, or "Couldn't load the data" when our own lookup failed before Gemini was asked. Key and model warnings have an **Open settings** button. If the app cannot reach the function at all, it shows its own default message.

A preset answer has a **Refine with AI** button for when the preset misread the question. It sends the question again with `refine: true`, which skips the presets. A Gemini answer replaces the preset one; if Gemini fails, the preset answer stays and the warning card is added.

Chats are kept in memory only. **New chat**, a page refresh or sign-out clears them. Questions and answers have a copy button (the text, not the cards). The last 10 messages are sent with each question so Gemini can follow up, with the names and ids of the records their cards showed.

### Preset answers

- **How-to:** greetings; approve, reject, block, delete, featured, ads, bookings, reports, statuses, withdrawals, refunds, memberships, reviews, sub-admins and roles.
- **To do:** "what needs my attention" (applications, resubmitted documents, open reports, pending withdrawals, support requests, missing refunds), pending approvals, document problems, support requests.
- **Accounts:** counts and lists by status, featured, top and best / worst rated accounts, platform overview, `find <name or email>`.
- **Bookings:** counts, lists by status, upcoming ones, a booking number (`BK-…`).
- **Money:** earnings, transactions, failed payments, refunds, missing refunds, withdrawals (by status, or a request number `WD…`), wallet balances.
- **Other:** user reports, reviews (count and average, recent, bad), memberships (active, expiring), ads, sub-admins and roles, settings values, "where is …" and policy pages.

Most counts and lists understand today, yesterday, this / last week, this / last month and last 7 / 30 days.

A question about what a policy **says** ("do the terms cover account deletion?") is never a preset: Gemini reads the published text first.

A preset matches only when it understands **every word**. One unknown word sends the question to Gemini, because a confident wrong answer is worse than a slower one. Words in any script count, so a mixed-language question goes to Gemini. To add one, add an entry to `INTENTS`: `need` (word groups that must appear), `allow` (other accepted words) and `run`. Never add negations or "why" to `FILLER`.

## Setup

1. Apply the migrations (`supabase db push`). The assistant's own are `20261208…`, `20261210000013`, `20261210000038` and `20261223000001_ask_guardup_full_coverage.sql`.
2. Deploy: `supabase functions deploy ask-guardup`. Always deploy it together with its migrations: the functions and the tools change in step.
3. In the admin panel, open **Settings → Ask GuardUp** and paste a Gemini API key.

### The API key

`admin_settings` can be read by anyone, so the key is kept in **Supabase Vault**. Admins can save, replace and remove it (`save_assistant_config`, `remove_assistant_api_key`) and see its last 4 characters. Only the service role can read it (`read_assistant_secret`), which the Edge Function does. The app no longer reads `GEMINI_API_KEY` or `GEMINI_MODEL` from `.env`.

## Tools

| Tool | Database function | Card |
|---|---|---|
| `get_user_counts` | `assistant_user_counts` | stats |
| `list_pending_approvals` | `assistant_pending_approvals` | records |
| `list_document_issues` | `assistant_document_issues` | records |
| `search_accounts` | `assistant_search_accounts` | records |
| `get_account_summary` | `assistant_account_summary` | details |
| `list_accounts` | `assistant_list_accounts` | records |
| `get_top_accounts` | `assistant_top_accounts` | records |
| `get_booking_stats` | `assistant_booking_stats` | stats |
| `list_bookings` | `assistant_bookings` | records |
| `get_booking_details` | `assistant_booking_details` | details |
| `list_upcoming_bookings` | `assistant_upcoming_bookings` | records |
| `get_booking_trend` | `assistant_booking_trend` | records |
| `get_revenue_summary` | `assistant_revenue` | stats |
| `get_report_stats` | `assistant_report_stats` | stats, records |
| `list_reports` | `assistant_reports` | records |
| `get_report_details` | `assistant_report_details` | details |
| `get_transaction_stats` | `assistant_transaction_stats` | stats |
| `list_transactions` | `assistant_transactions` | records |
| `list_missing_refunds` | `assistant_missing_refunds` | records |
| `get_withdrawal_stats` | `assistant_withdrawal_stats` | stats |
| `list_withdrawals` | `assistant_withdrawals` | records |
| `get_wallet_balances` | `assistant_wallet_balances` | records |
| `get_review_stats` | `assistant_review_stats` | stats |
| `list_reviews` | `assistant_reviews` | records |
| `get_membership_stats` | `assistant_membership_stats` | stats |
| `list_memberships` | `assistant_memberships` | records |
| `get_admin_team` | `assistant_team` | records |
| `get_attention_items` | `assistant_attention` | stats |
| `list_location_shares` | `assistant_location_shares` | records |
| `get_service_coverage` | `assistant_service_coverage` | records |
| `get_ad_overview` | `assistant_ad_overview` | stats, records |
| `list_ads` | `assistant_ads` | records |
| `get_support_requests` | `assistant_support_requests` | records |
| `get_platform_settings` | `assistant_platform_settings` | details |
| `get_catalog` | `assistant_catalog` | stats |
| `get_policy_content` | `assistant_policy_content` | records |
| `get_admin_guide` | none (`guide.ts`) | link |
| `open_page` | none | link |

### What the figures mean

- **Accepted bookings** are `CONFIRMED` and `COMPLETED` ones. Booking value, commission, trends and rankings count these.
- **Platform earnings** (`assistant_admin_earnings`) is the **Total Earnings** of the Transactions page, for a period: the admin's completed credits, less the membership discounts the platform paid for. Booking commission counts there once the booking is completed. Same formula as `get_admin_total_earnings()`: change both together.
- **Money per reason** (`volume_by_reason`) counts completed transactions once. A fee is stored twice, as the payer's debit and the admin's credit, so only the payer's side is summed; booking commission is the admin's credits less debits.
- **Wallet balances** use the formula of `wallet_balance_for()` (see [withdrawals.md](withdrawals.md)).
- **Missing refunds** are bookings that were paid, then rejected, cancelled or expired, and have no completed `booking_refund` 10 minutes later.
- **Accounts** are customers, bodyguards and companies. Admins and sub-admins are not counted or searchable; `get_admin_team` lists sub-admins.

`guide.ts` is the only hand-written knowledge: the how-to presets and `get_admin_guide` both read it. Update it when an admin flow changes.

`get_policy_content` sends the published English text (HTML removed, at most 20,000 characters per audience, flagged when cut). Gemini is told to say it does not know when no tool gives the answer.

## Safety rules

- Every database function is `STABLE` (Postgres rejects writes inside it), `SECURITY INVOKER` (row level security applies) and admin only. `anon` cannot execute them.
- Account and booking results never contain emails, phone numbers, addresses, special instructions, bank details, file URLs or support message text. Policy text is already public and is sent as written, including any contact details in it. `search_accounts` matches an email but does not return it.
- Shown on the card but removed from what the model receives: a report's description, what a review says, and the coordinates of a bodyguard sharing their location. The reported chat is never read. The admin note of a report is sent.
- All money is US dollars.
- Withdrawals come without bank details. The admin reads those on the Withdrawals page.
- Only the super admin can use it. A sub-admin is refused, whatever their role.
- Not covered: who has blocked whom (admins cannot read `user_blocks`), chats, saved profiles, and the notifications sent to a user.
- Results do contain names, company names, ad titles, and rejection, cancellation and suspension reasons. These reach the model provider, so use a paid tier that does not train on them. Some of this text is written by users: treat it as data, not instructions.
- A failed lookup returns an error to the model, never zeros or an empty list.

## Cards

Tools return `{ data, blocks }`. `data` goes to the model; `blocks` go to the app. The block format is defined in `_shared/assistant/blocks.ts` and parsed by `assistant_block.model.dart`; change both together. Code builds the blocks from query results, so the model cannot invent a number or a link. Unknown block types and pages are ignored by the app.

**Which cards appear.** A preset shows its own card. For a Gemini answer, tool cards are hidden unless the model names them in a last line, `CARDS: 1, 3` or `CARDS: none`, which the function removes. It is told to show one when the admin asked to see something, needs its button, or the answer names a record they may want to open. If the line is missing, the last lookup's cards are shown. If the line holds account ids instead of numbers, those accounts are looked up with `get_account_summary` and shown.

**Records on screen.** The app adds an `On screen:` note with record ids to earlier answers in the history, so follow-ups like "open that one" work. The function moves the note to the next question before calling Gemini, and removes any such line from the answer.

Single records open in a side panel (user, company bodyguard, booking, report). Listings, settings and policy pages open as pages. A listing link can preselect its chips: `status` on users, bookings, reports, ads, transactions and withdrawals, and `reason` on transactions.

## Changing it

When a feature is added or changed, check these together: the `assistant_*` function (new migration), `tools.ts`, the rules in `gemini.ts`, `guide.ts`, a preset in `intents.ts`, and the table above. A new page or badge also needs `blocks.ts`, `assistant_page.enum.dart` / `assistant_badge_kind.enum.dart`, `assistant_navigator.dart` and `assistant_badge.extension.dart`.

Type-check the function before deploying (`npx -p typescript tsc -p supabase/functions/tsconfig.json`; outside Deno it always reports `Deno` and the `esm.sh` imports as unknown, so look for errors in `_shared/assistant/`). A call to a helper that does not exist is otherwise found only when an admin asks, as "The lookup failed".
