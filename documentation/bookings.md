# Bookings

A customer books one or more bodyguards, either independent guards or a company's guards, for the same hours on every day of a date range.

## Booking window: start to end

A booking is one continuous stretch: **start date + start time** to **end date + end time**, e.g. 14 Dec 10:00 to 17 Dec 18:00 (`BookingRange`). The whole stretch is booked; the weekly availability only decides **what is charged**. This replaces the daily windows of `20261214000002_daily_booking_windows.sql`. The database needs no change: its clash checks already compare `start_date + start_time` with `end_date + end_time`, so a slot can span several days.

- **Rows:** one `booking_slots` row per guard, from the start to the end of the booking. `hours` is the guard's billed hours. The range is at most `admin_settings.max_booking_days` days (default 90, set in the admin panel under Settings → Bookings; `20261215000001_add_max_booking_days_to_admin_settings.sql`); the start must be in the future; the duration must be at least `admin_settings.minimum_booking_hours`.
- **Busy (`booking_slots`):** a guard cannot be booked when a `CONFIRMED` booking overlaps the range (`get_busy_periods`; `BookingPeriodCubit.busyBetween`). A popup lists those bookings per guard. Pending, rejected and cancelled bookings do not block. Availability never blocks.
- **Hours charged (`user_availabilities`):** `BookingHours.of(range, availabilities)` adds up, for every working window of the guard that falls in the range, the time inside the range. A window that runs past midnight belongs to the day it starts; "11:59 PM" is the end of the day. A day off adds nothing. The total is **rounded up to a whole hour** per guard. A guard with no working hours in the range cannot be booked.
- **Price:** per guard, billed hours × hourly rate; the booking subtotal is the sum over guards. Guards of one booking therefore usually have different hours. `bookings.calculated_duration` is `subtotal ÷ sum of hourly rates`, so the detail screen's "hours × rates" matches the subtotal.
- **Stored calculation:** `booking_slots.billing_windows` (JSONB, `20261215000000_booking_slot_billing_windows.sql`) keeps the windows that were charged for the slot's guard: `[{"start": "2026-12-14T10:00:00.000", "end": "2026-12-14T18:00:00.000", "minutes": 480}, …]`, in the booking location's wall clock time. `hours` is their total, rounded up. It is written once when the booking is created, so a later change of the guard's availability does not change an existing booking. Bookings made before the column existed have `[]` and show no breakdown.
- **ⓘ** (`RangeBillingInfoButton`) opens the calculation per guard: each working window with its hours, the rounding, and `hours × rate = amount`. It is on the booking screen (calculated live from the availability) and on the **Payment Summary** card of the booking details (read from `billing_windows`).
- **No availability set** (no day marked as working): the admin's `default_start_hour`–`default_end_hour` applies to every day (`20261214000003_default_availability_hours.sql`: `effective_availability`, used by the search and by `is_available_now`; `withDefaultHours` in the app). The guard sees a "set your availability" banner on the home screen, the company sees one on the guard's card and details. A guard therefore cannot block the whole week by unticking every day.
- **Available all the time** in the availability form ticks every day with 12:00 AM to 11:59 PM; it still has to be saved.

**Release order:** apply the migration before shipping the app.

## Schema

Migrations: `20261130000000_create_bookings_table.sql`, `…04_remove_ongoing_completed_booking_status.sql`, `…05_add_rejected_booking_status_and_reason.sql`, `…06_booking_customer_info_computed_field.sql`, `…07_booking_notifications_trigger.sql`, `20261202000001_bodyguards_available_for_slots.sql`, `20261210000001_add_timezone_to_bookings.sql`, `20261210000002_booking_expiry_in_booking_timezone.sql`, `20261210000018_…` (superseded), `20261210000019_booking_location_notification_types.sql`, `20261210000022_booking_location_shares.sql`, `20261210000023_location_share_links.sql`, `20261214000002_daily_booking_windows.sql`, `20261223000002_location_view_link.sql`, `20261223000003_location_view_guard_photo.sql`.

| Object | Notes |
|---|---|
| `public.bookings` | `customer_id` → `users.id`, `bodyguard_ids UUID[]` → `bodyguards.id`, `company_id` → `companies.id` (null for independent guards), pricing columns, `address`, `rejection_reason`, `cancellation_reason` / `cancelled_by` / `cancelled_at`. |
| `bookings.location_view_token` | Token of the customer's family tracking link, `NULL` when there is none. See [Family tracking link](#family-tracking-link). |
| `public.booking_slots` | One row per guard and booking: the stretch from `start_date`/`start_time` to `end_date`/`end_time`, the billed `hours` and how they were counted (`billing_windows`); optional `bodyguard_id`. Cascades with the booking. |
| `public.booking_status` | `PAYMENT_PENDING`, `PENDING`, `CONFIRMED`, `COMPLETED`, `REJECTED`, `CANCELLED`, `EXPIRED`. See [Status and payment](#status-and-payment). |
| `is_completed(bookings)` | Computed field: still `CONFIRMED` but every slot has ended in the booking's `timezone`, i.e. finished and waiting for the hourly job to set `COMPLETED`. Select it by name (`is_completed`). |
| `customer_info(bookings)` | Computed field with the customer's `id`, `name`, `profile_image_url` for callers who cannot read `public.users` (guards, companies). |
| `bodyguards_available_for_slots(p_slots)` | RPC returning `SETOF public.bodyguards` who can work every slot in `p_slots` (`date`, `start_time`, `end_time`; an end before the start is the next day): inside `listing_availabilities` and no overlapping `CONFIRMED` booking. |
| `get_busy_periods(p_bodyguard_ids, p_start, p_end)` | RPC returning the `CONFIRMED` slot rows that overlap the range; used by the app before booking. |
| `trg_bookings_confirm_only_pending` | Only a `PENDING` booking can become `CONFIRMED`; a rejected, cancelled or expired one raises an error (`20261210000010_only_pending_bookings_can_be_confirmed.sql`). |
| `trg_bookings_confirmed_conflicts` | Trigger on `bookings` status → `CONFIRMED`: raises an error (`23P01`) if any slot overlaps an already-`CONFIRMED` booking for the same guard, and sets other overlapping `PENDING` bookings for those guards to `REJECTED`. |
| `public.booking_location_shares` | Live location sharing, one row per booking + guard. See [Live location sharing](#live-location-sharing). |

Blocking an account rejects the pending bookings between the two: see [user_blocks.md](user_blocks.md).

RLS: customers see their own bookings, guards see bookings that include them, companies see bookings with their `company_id` or their guards, admins (`is_admin()`) see all. The RLS policies still let admins update and delete bookings, but the admin panel does neither.

## Status and payment

| Status | Set when | Money |
|---|---|---|
| `PAYMENT_PENDING` | The customer creates the booking. The provider is not notified yet. | None. If the customer closes checkout, the booking is deleted; one that is never paid is deleted after 24 hours. A declined card changes nothing: the customer can try another one. |
| `PENDING` | `stripe-webhook` receives `payment_intent.succeeded`. The provider is notified. | `booking_payment` debit for the customer. |
| `CONFIRMED` | The guard or company accepts. | None. |
| `COMPLETED` | The hourly job, once the last slot has ended. | Payout and commission, see [Pricing & Payouts](#pricing--payouts). |
| `REJECTED` | The guard or company rejects, or another overlapping booking is confirmed. | Full refund. |
| `CANCELLED` | The customer cancels a `PENDING` booking in the app. | Full refund. |
| `EXPIRED` | The hourly job, when a `PENDING` booking reaches its start time without an answer. | Refunded automatically. |

- **Payment:** `create-payment-intent` calculates the price again (`price_booking()`) and charges it only when it is the total the app stored, and only while the booking is `PAYMENT_PENDING`. Only the server can mark a booking as paid, and the app cannot change its price after it is created; see [payments.md](payments.md).
- **Refund:** the trigger `trg_bookings_rejected_refund` runs when a `PENDING` booking becomes `REJECTED` or `EXPIRED`, and when a `PENDING` or `CONFIRMED` one becomes `CANCELLED`. It calls the `refund-booking` Edge Function, which refunds the whole Stripe payment and records a completed `booking_refund` credit. It runs once per booking.
- **Expired bookings** are refunded since migration `20261223000000_refund_expired_bookings.sql`. Ones that expired before it are not refunded by themselves: the query in the migration header, or Ask GuardUp ("any missing refunds?"), lists them. Call `refund-booking` with `{ "booking_id": "<id>" }` as the super admin to refund one.
- **Hourly job:** pg_cron `booking_expiry_hourly_check` runs `process_pending_booking_expiries()` (latest version: `20261210000027`).
- **Cancelling a confirmed booking:** the database would refund it in full (`20261217000001`), but neither app offers it. There is no cancellation window or fee; the policy is waiting for the client.

### Known issues

- `20261210000027` replaced the job of `20261210000002` and went back to `Asia/Kolkata` for every booking. Outside India, bookings complete (and pay out) or expire at the wrong time.

## Live location sharing

The customer asks to track the guard; the guard (or the company for a company booking) approves. Mobile app only, on `BookingDetailScreen` for a `CONFIRMED`, not completed booking.

### Table `booking_location_shares`

One row per booking + guard (`unique (booking_id, bodyguard_id)`):

| Column | Meaning |
|---|---|
| `status` | `shared_location_status`: `paused` (default), `pending`, `rejected`, `approved` |
| `reason` | Rejection reason. Kept through a re-request, cleared by the row trigger on `approved` |
| `lat`, `lng`, `accuracy`, `position_updated_at` | The guard's latest position. Only kept while `approved`; any other status clears it |
| `expires_at` | End of the booking's last slot in the booking's timezone |

The apps never write the table (select-only RLS for whoever can see the booking). Everything goes through functions:

| Function | Caller | Does |
|---|---|---|
| `request_location_share(booking)` | customer | Creates or resets a `pending` row for every guard; rows already pending or approved are left alone. One notification to the provider |
| `respond_location_share(booking, status, reason)` | company (all rows) or guard (own row) | `approved` / `rejected` from `pending` (reason required to reject), `paused` from `approved`. Notifies the customer on approve and reject |
| `push_my_location(lat, lng, accuracy)` | guard | Writes the position into **every** approved, unexpired row of the signed-in guard (confirmed bookings only). Returns the rows updated |
| `my_sharing_booking_ids()` | guard | Bookings the guard is sharing (approved, unexpired) |
| `stop_my_location_sharing()` | guard | Pauses all the guard's approved, unexpired rows |

A trigger makes a row **read-only once `expires_at` has passed**. The booking-level state shown in the apps is computed from the unexpired rows (`BookingLocationShareX` in `booking.extension.dart`): `approved` beats `pending` beats `rejected`, otherwise `paused`.

### Screens

`BookingLocationBanner` is a compact strip on the booking detail screen only (not on cards) while the booking is confirmed and not completed. Each action names what it acts on (**Approve location**, **Reject location**, **Pause location sharing**).

| Status | Customer sees | Guard / company sees |
|---|---|---|
| `paused` | **Track Live Location**: tap sends the request (rows → `pending`) | nothing |
| `pending` | Banner "Location request pending"; tapping Track repeats the "request sent" message | Banner "Live location requested" with **Reject location** / **Approve location** (reason required) |
| `rejected` | Red banner with the reason; Track sends a new request | nothing |
| `approved` | Tap opens the live map. Banner "Share with family" with **Share link**, and **Stop link** once a link exists | Banner "Sharing live location" with **Pause location sharing** |

While a family link exists, the customer also sees **Stop link** in the other three states.

The customer's **Track Live Location** button on the booking list card sends the same request. `SharedLocationScope` provides the cubit and handles results.

### Tracking screen

`BookingTrackingScreen` (`/booking-tracking/:id`, opened from "Track location" once the share is approved) shows a `flutter_map` map with OpenStreetMap tiles.

- `BookingTrackingCubit.start(bookingId)` loads the booking (names, photos) and then subscribes to `BookingRepository.watchLocationShares`, a realtime stream of that booking's `booking_location_shares` rows. Leaving the screen closes the cubit, which cancels the stream.
- Migration `20261210000024_booking_location_shares_realtime.sql` adds the table to the `supabase_realtime` publication.
- `TrackedPoint.collect` turns rows with a `lat`/`lng` into markers (guard photo; a faded GuardUp shield without one, while it loads and when it cannot be loaded), plus the customer's own device position from `DeviceLocationCubit`. Tapping a marker shows the name and "updated" time using the `timeAgo` extension.
- Public OSM tiles are for light use; move to a paid tile provider before heavy production traffic.

### Guard device

**Approving** (`SharedLocationCubit.approve(guardUserId:)`): first `GeolocatorLocationService.ensureAlwaysAccess()` (GPS on, "always" permission). If it fails the request stays `pending` and the app offers the settings that fix it. Once ready the rows become `approved` and `LiveLocationTracker` (singleton, background stream with a foreground notification) calls `push_my_location` at most every 10 s. **Pause** stops it when no other booking is sharing. The tracker also stops by itself when `push_my_location` returns 0 (nothing approved and unexpired is left: paused elsewhere, expired or cancelled). A company approving only changes the status; it starts no tracking.

**After an app restart** (`LocationSharingResumeScope` around the guard home, `LocationSharingResumeCubit`): `my_sharing_booking_ids()` lists what is still shared. None: nothing happens. Access ready: tracking resumes silently. Access missing (for example GPS was turned off): a popup asks to turn it back on. **Confirm** requests the access or opens the settings (the app re-checks when the guard returns). **Cancel**, a refused permission, or still no access calls `stop_my_location_sharing()`. A failed lookup (offline) changes nothing.

### Share links for company guards

A company-managed guard has no account, so the company sends a link and the guard shares from the phone's browser.

1. The company approves the request (all guard rows `approved`). In the booking detail, under each company-managed guard, **Share location link** appears (`GuardLocationLink`), with "Waiting for the guard to open the link" or "Sharing · updated 2 min ago".
2. Tapping it calls `create_location_share_link(booking, guard)` and opens the system share sheet with `https://<web host>/share-location/<token>`. Each tap makes a **new** link and replaces the previous one for that guard on that booking. The host is `AppEnvironment.config.webBaseUrl` (`WEB_BASE_URL` in `.env`, default `https://guardup-991fd.web.app`).
3. The guard opens the link: `LocationShareScreen` in `guardup_admin` (public route `/share-location/:token`, no login). Tapping **Start sharing** shows the browser's location prompt and starts sending a position every 5 s through `push_location_by_token`. The screen is kept on (wake lock).
4. `push_location_by_token` writes the position into **every** approved, unexpired row of that guard. It returns how many are still shared; **0** (paused, expired, cancelled) stops the page ("Sharing has ended").

| Object | Notes |
|---|---|
| `booking_location_share_tokens` | SHA-256 of the token per share row. No grants for any client role; only the functions read it |
| `create_location_share_link` | Company that manages the guard, guard in the booking, row `approved` and unexpired, booking `CONFIRMED`. Returns the raw token once |
| `location_share_info(token)` | `anon`. `active` (booking number, guard, company, expiry), `ended` or `invalid` |
| `push_location_by_token(token, lat, lng, accuracy)` | `anon`. Rejects bad coordinates; rows written less than 2 s ago are skipped but counted |

A token is deleted as soon as its row leaves `approved` (pause, reject), so approving again does not revive an old link. Anyone with a live link can send positions for that guard until then.

**Limits of a web page.** It reports only while the tab is open and the browser is not suspended: a locked phone or a backgrounded tab (especially iOS Safari) stops it. The customer should read "last updated X ago" rather than assume the guard is live. iOS only opens `/download` in the app (`apple-app-site-association`), so share links always open in the browser.

### Family tracking link

Once sharing is `approved`, the customer can let family follow the guard in any browser, without the app or an account. It is a separate link from the one a company sends its guard: this one only reads.

1. **Share link** (`BookingLocationBanner`, `LocationViewLinkCubit.share`) calls `create_location_view_link(booking)` and opens the system share sheet with `https://<web host>/track/<token>`. Sharing again gives the **same** link, so the ones already sent keep working.
2. The visitor opens `LocationViewScreen` in `guardup_admin` (public route `/track/:token`): a full-page map with a marker per guard (their photo, or a faded GuardUp shield), their names and "Updated 1 minute ago". It reads `location_view_info(token)` every 8 s (`locationViewIntervalProvider`).
3. **Stop link** (after a confirmation) calls `stop_location_view_link(booking)`: the link stops working at the visitor's next read. Sharing again makes a new link.

| Object | Notes |
|---|---|
| `bookings.location_view_token` | One link per booking. `trg_bookings_protect_location_view_token` refuses a direct write from a client, because the parties may update their booking row |
| `create_location_view_link(booking)` | The booking's customer only; booking `CONFIRMED` with an `approved`, unexpired share. Returns the token |
| `stop_location_view_link(booking)` | The booking's customer only, at any time |
| `location_view_info(token)` | `anon`. The state, and while `active` each sharing guard's name, photo, position and update time (`20261223000003_location_view_guard_photo.sql` added the photo). Never the address, phone numbers, prices or the customer |

| State | When | Page shows |
|---|---|---|
| `active` | A share is `approved` and unexpired | The map; "Waiting for the location…" for a guard without a position yet |
| `paused` | The booking is on, but nobody is sharing | "Sharing is paused"; the map returns by itself after a new approval |
| `ended` | Booking not `CONFIRMED` any more, or all shares expired | "This booking has ended"; stops reading |
| `invalid` | Unknown or stopped link | "This link is no longer valid"; stops reading |

- **Anyone with the link can watch** until the booking ends or the customer stops it. The guard is told so before approving (`locationRequestedMessage` in the app, `shareLocationIntro` on the share-location page).
- The page shows the **guards'** positions. The customer's own position is never stored, so family cannot see it.
- Everyone who can read the booking row (its guards, company, admins) can also read the token.
- **Release order:** migration, then the web app (the page), then the mobile app (the button).

### Notifications

Sent by the functions (once per request, not per row): `BOOKING_LOCATION_REQUESTED` to the provider (company user, or the guard users), `BOOKING_LOCATION_APPROVED` / `BOOKING_LOCATION_REJECTED` (with the reason) to the customer. Pausing sends nothing. Tapping opens the booking details (`data.booking_id`).

## Time zones

Slot dates and times are wall-clock values at the booking location. The apps show them as stored; do not convert them with `toLocal()` or `toUtc()`.

The booking detail screens label the zone so nobody reads the times as their own: the app adds a "Time zone" row under Booking start/end, the admin panel adds "Times in GMT+5:30 · Kolkata" to the Schedule subtitle. The label comes from `String.timezoneLabelAt` (`core/extensions/timezone.extension.dart`, `timezone` package): the zone's offset **on the slot's date** (so daylight saving is right) plus its city. Store the IANA name, not an offset.

`bookings.timezone` holds the location's IANA name (e.g. `Europe/London`). `buildCreateBookingRequest` derives it from the booking coordinates (`lat_lng_to_timezone`, offline). Without a zone the database uses `Asia/Kolkata`, which also covers bookings made before this column. Unknown names are rejected, and only an admin can change the zone of an existing booking.

`is_completed` uses this zone. Still fixed to `Asia/Kolkata`: guard "available now", and the hourly job that completes and expires bookings and sends expiry reminders (see [Known issues](#known-issues)). Promotion dates use the company's zone (see `promotions.md`).

## Mobile app booking flows (`guardup/lib/features/booking/`)

`GuardBookingScreen` uses `BookingRangePicker` (`shared/widgets/booking/`) and shows an ⓘ next to the operative cost (`RangeBillingInfoButton`). `BookingPeriodPicker`, `BookingPeriod` and `BillingInfoButton` belong to the earlier date-first company flow, which is kept but no longer opened.

**One guard or several** (`GuardBookingScreen`, `/guard-booking`, `extra`: a guard, or a `List<BodyGuardModel>`). It shows one summary card per guard, the picker, the location and the payment summary (the hourly rates of all guards add up). `BookingPeriodCubit.loadAvailabilities` loads each guard's weekly availability. On **Next** it calls `get_busy_periods`; if a guard has a confirmed booking in the range, a popup lists them and nothing is created. It pops `true` once booked.

**Company** (Book now on a company): guards first, then the date and time.

1. `CompanyGuardPickerScreen` (`/company-guard-picker`, `CompanyGuardPickerArgs`: company, optional `initialBodyguard`): the company's ACTIVE guards with multi-select, search (name or service area) and filters. **Next** opens `GuardBookingScreen` with the selected guards.
2. `GuardBookingScreen` as above.

`CompanyBookingScreen` / `CompanyGuardSelectionScreen` (date and time first, then guards) are the previous flow. They are kept and still routed, but nothing opens them.

Both flows create the booking (`BookingActionCubit`) **before** opening `PaymentSuccessScreen`, so the receipt shows the stored booking number, amount and date. There is no separate confirmation screen: **Go Back** leaves the receipt and the booking form(s), returning to where the booking was started.

`PaymentSuccessScreen` is shared by bookings, ads and the registration fee. `PaymentSuccessArgs` takes the `transaction` (`referenceType` + `referenceId`, optionally the `booking` or `promotion`), the paying `user`, and optionally `buttonText`, `nextRoute` and `nextExtra`. With a `nextRoute` the button reads **Next** and opens it; without one it reads **OK** and pops. Back is disabled.

## Admin panel (`guardup_admin/lib/features/bookings/`)

The admin only **views** bookings. The customer, guard or company creates, confirms, rejects and cancels them in the app. The admin panel makes no writes to bookings: `BookingRepository` throws on `addOrUpdate`, `updateMany`, `delete` and `deleteMany`.

- `BookingRepository` extends `BaseSupabaseRepository<BookingModel>`. `getPaginated` takes `BookingFilters` (status, party, search on `booking_number` / `address` / guard name). Lists are ordered by `starts_at` (the earliest slot start, computed field from `20261215000003_booking_starts_at_computed_field.sql`), newest first. `getDetails` orders the slots and loads the assigned bodyguards from `bodyguard_ids`.
- `BookingsManagementScreen` (`/bookings`) has one tab per status. Each listing is a `bookingControllerProvider(BookingListKey)` instance, where the key is `(status, party)`.
- `BookingDetailsScreen` has no actions on the booking. It links to the customer, the company, each bodyguard (user details for a self-registered guard, the company-bodyguard panel otherwise) and, for a cancelled booking, the user who cancelled it.
- A `COMPLETED` booking, or a confirmed one with `is_completed = true`, is shown as **Completed** (`BookingStatusChip`).

### Dashboard booking stats

The dashboard has a **Bookings** card next to the **Users** card. It counts `bookings` per status (`DashboardStatsRepository.getBookingStats`, filtered by `created_at` with the card's date filter) and shows one item for every `BookingStatus`, so it has no status dropdown. Tapping a status opens `/bookings?status=<API_VALUE>` (`BookingsManagementScreen.location`), which selects that status' filter chip. A missing or unknown `status` shows **All**.

### "See Bookings" from a user's details

`UserDetailsScreen` shows **See Bookings** for customers, companies and guards that have been approved (approved, blocked or deleted). It opens `/bookings` with a `BookingPartyFilter` as the route `extra`:

| User role | Filter |
|---|---|
| Customer | `customer_id = users.id` |
| Company | `company_id = companies.id` |
| Guard | `bodyguard_ids @> {bodyguards.id}` |

The table shows the filter as a removable chip. Removing the chip shows all bookings again.

## Pricing & Payouts

`buildCreateBookingRequest` (`guardup/lib/features/booking/data/models/create_booking_request.model.dart`) computes and persists both the rates/percentages and the resulting amounts on `public.bookings` so later changes to `admin_settings` do not affect existing bookings:

- `subtotal_amount = sum(hourly_rates) × calculated_duration`
- `taxable_amount = subtotal_amount - discount_amount`
- `tax_amount = taxable_amount × (tax_percent / 100)`
- `total_amount` (customer total) `= taxable_amount + tax_amount`
- `platform_commission_amount = subtotal_amount × (platform_commission / 100)` (on the pre-discount subtotal: the platform absorbs the discount)
- Provider payout (guard or company) `= subtotal_amount - platform_commission_amount` (`= total_amount - tax_amount + discount_amount - platform_commission_amount`). A discount never lowers the provider's payout; it only reduces the platform's take.

**Membership discount:** when the customer has an active membership (`UserModel.currentMembership`), the booking screens set `discount_amount = UserMembershipX.discountFor(subtotal)`: the percentage (up to `discount_upto`) or flat amount of the plan **as bought** (`plan_snapshot`), never more than the subtotal. The booking summary shows it as a green "Membership discount" row with the plan's discount under it (`20% off, up to $500` or `$200 off`). tax is charged on the discounted amount. The platform absorbs it (see commission above), so the guard's payout is unchanged. Like tax and commission, the server calculates it again before charging (see [payments.md](payments.md#price-of-a-booking)).

Display per role:
- **Customer** (checkout, `BookingCard`, `BookingDetailScreen`): sees Base Amount (`subtotal_amount`), Discount (if any), Tax, and Total Amount (`total_amount`).
- **Guard / Company** (`BookingCard`, `BookingDetailScreen`): sees Base Amount (`subtotal_amount`), Discount (if any), `- Platform Commission`, and their net payout (`subtotal_amount - platform_commission_amount`).
- **Admin** (`_FinancialSection` in `guardup_admin`): sees Base Amount, Discount (if any), Tax, Total Amount, Platform commission, Membership discount (paid by platform), Platform net (`platform_commission_amount - discount_amount`), and Bodyguard / Company Gets (provider payout).

**Settlement on `COMPLETED`** (`handle_booking_completed_payout`, migration `20261215000010`). Example: base $10, discount $1, tax 5% = $0.45, commission 10%:

| Party | Amount | Transaction |
|---|---|---|
| Customer pays | `(base - discount) × (1 + tax)` = $9.45 | `booking_payment` debit |
| Guard / company | `base - commission` = $9.00 (tax is never included) | `booking_payout` credit |
| Tax | $0.45 | pass-through, not platform revenue |
| Admin net | `commission - discount` = $0 | see below |

Admin net `> 0` writes a `booking_commission` **credit**, `< 0` a `booking_commission` **debit** of the absolute value (title "membership discount"), `= 0` writes nothing. `get_admin_total_earnings()` is admin credits minus these booking debits. Bookings completed before this migration were credited the tax to the provider; they are not corrected automatically.

`starts_at(bookings)` is a `timestamptz`: the earliest slot start read in `bookings.timezone` (`20261215000011`), so lists ordered by it are in true time order across time zones.

### Admin panel search

In `guardup_admin`, the bookings list search matches `booking_number`, `address`, the customer's name, email or phone, the assigned guards' names and the company name; the transactions list search matches title, gateway id and the paying user's name, email or phone. PostgREST cannot OR a parent column with an embedded one, so `BaseSupabaseRepository.buildSearchFilterWithUsers` first looks up matching `users` ids and adds `customer_id.in.(...)` / `user_id.in.(...)` to the same `or` filter (capped at 200 users).
