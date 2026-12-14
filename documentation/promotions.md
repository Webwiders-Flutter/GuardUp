# Ads & promotions

A security company pays a fee to show a banner ad for a fixed number of days.

Built: the admin settings, the database, the ad slider on the customer home screen, the company's screens to create, edit and switch ads, and the admin's ad list with free publishing for a company. Payment is not connected to a gateway yet.

## Settings

`public.admin_settings` (migration `20261207000001_add_ad_settings_to_admin_settings.sql`):

| Column | Type | Meaning |
|---|---|---|
| `ad_fee` | `NUMERIC(10,2)`, default `0` | Fee for one ad. |
| `ad_duration_days` | `INTEGER`, default `7`, at least `1` | Days one ad runs, counting the start date. |

Set in the admin panel → Settings → Fees & Taxes → Ads & Promotions.

## Table

`public.promotions` (migration `20261207000002_create_promotions_table.sql`):

| Column | Type | Notes |
|---|---|---|
| `id` | `UUID` | |
| `company_id` | `UUID` | `companies.id`, deleted with the company. |
| `banner_url` | `TEXT` | Optional since `20261214000005`; `NULL` without a picture. |
| `title` | `TEXT` | Required. |
| `description` | `TEXT` | Optional. |
| `start_date`, `end_date` | `DATE` | Both inclusive. |
| `amount` | `NUMERIC(10,2)` | Fee when the ad was created. |
| `status` | `promotion_status` | `ACTIVE` (default), `DEACTIVE` (switched off by the company) or `BLOCKED` (taken down by an admin). |
| `suspension_reason` | `TEXT` | Why an admin suspended it. Null unless `BLOCKED` (migration `20261207000008`). |
| `created_at`, `updated_at` | `TIMESTAMPTZ` | |

An ad is **live** when `status = ACTIVE` and today (Asia/Kolkata) is within `start_date`..`end_date`. An ad past its `end_date` keeps its `ACTIVE` status, so always check the dates too.

## Rules enforced by the database

- When a company creates an ad, `amount`, `end_date` and `status` are set from the settings, whatever the app sends. `start_date` defaults to today and cannot be in the past.
- A company cannot change an ad's company, price or dates afterwards, set `BLOCKED`, or edit a blocked ad.
- Admins and the service role can pass their own values.

| Who | Can |
|---|---|
| Any signed-in user | Read live ads of active companies. |
| Company | Read its own ads; create one while its account is active; edit title, description, banner and `ACTIVE` / `DEACTIVE` on ads that are not blocked. |
| Admin | Everything. |

## Customer home slider

`get_random_live_promotions(p_limit)` (migration `20261207000005_get_random_live_promotions.sql`) returns up to `p_limit` live ads in random order. It also skips companies with expired documents, like the customer company list.

The app (`guardup/lib/features/promotions/`) asks for 5 when the home screen opens and on pull to refresh. Every banner shows the "GuardUp Elite" badge; "Book Now" opens the company's details. With no live ads the section is hidden. An ad without a banner shows a GuardUp backdrop (`PromoBackdrop`); the company can also remove a banner when editing.

## Company screens

Company home or profile → "Promote your company" → the list of its ads (paginated), in three tabs: **Active** (live and scheduled), **Off** (switched off or blocked) and **Expired**.

- **Create:** optional banner image (cropped 16:9), title, optional description and start date. The screen shows `ad_fee` and `ad_duration_days`; the user confirms payment, then the image (if any) is uploaded and the row is created. A paid ad then shows the shared payment success screen, and **OK** returns to the ad list.
- **Edit:** image, title and description only, free of charge.
- **Turn off / on:** sets `DEACTIVE` / `ACTIVE`. The end date does not move.
- **Repost** (expired ads): opens a new ad prefilled with the old title, description and banner. It is paid like any new ad.
- **One ad at a time:** while the company has an ad that has not passed its end date (live, scheduled, off or blocked), **Create ad** is disabled with a note and **Repost** is disabled. Both are hidden until the check succeeds; pull to refresh retries it. The database refuses a second such ad too (migration `20261209000003_one_unexpired_ad_per_company.sql`, date in IST).
- Expired and blocked ads cannot be changed in the app.

## Banner storage

Public bucket `promotions` (migration `20261207000006_create_promotions_bucket.sql`), images up to 5 MB, in `<user_id>/`. A replaced banner is deleted unless another ad (a repost) still uses it.

## Admin panel

Operations → **Ads** (`guardup_admin/lib/features/promotions/`), or **See Ads** on a company's details.

- Filter chips: All, Active (live and scheduled), Off, Suspended, Expired. Search matches the title, description and company name (`company_name(promotions)` computed field, migration `20261209000004_promotion_company_name_computed_field.sql`).
- The details panel shows the banner beside the status, title and description (long text opens with **Show more**, and the banner opens full screen), with any suspension reason below, then schedule and fee, and the company. Suspend / Restore is pinned to the bottom.
- The dashboard's **Ads** card counts ads created in the chosen period under Active, Off, Suspended and Expired; tapping one opens the list on that chip.
- **Add Ad** publishes an ad on behalf of a company without payment: pick a company with an active account, add an optional banner, a title, optional description, start date (today or later) and end date. The length is free (not tied to `ad_duration_days`) and `amount` is saved as `0`. The banner goes to the admin's own folder in the `promotions` bucket. One unexpired ad per company still applies.
- **Suspend** asks for a reason and sets `BLOCKED`; **Restore** sets `ACTIVE` and the reason is cleared.

## Notifications

When an admin creates an ad, a database trigger (`handle_admin_promotion_created`, migration `20261214000001`) sends the company an in-app and push notification (`PROMOTION_CREATED`) with the title and run dates. Tapping it opens the company's ads. Ads a company buys itself send nothing.

A database trigger (`handle_promotion_notifications`) sends the company an in-app and push notification when an ad becomes `BLOCKED` (`PROMOTION_SUSPENDED`, with the reason) or stops being `BLOCKED` (`PROMOTION_RESTORED`). `data.promotion_id` names the ad. A suspended ad is listed under the company's **Off** tab; tapping its "Suspended by admin" tag shows the reason.

## Limits

- No payment is checked. Until the payment step exists, an active company that calls the API directly gets a live ad without paying.
