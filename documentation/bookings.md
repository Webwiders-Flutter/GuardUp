# Bookings

A customer books one or more bodyguards, either independent guards or a company's guards, for the same hours on every day of a date range.

## Daily booking windows

The customer picks a start date, an end date, a daily start time and a daily end time (whole hours), e.g. 14 to 20 Dec, 09:00 to 17:00. Since `20261214000002_daily_booking_windows.sql`:

- **Rows:** one `booking_slots` row per guard and day. A night shift (end time before start time) ends on the next day: `end_date = start_date + 1`. The range is the days shifts start on, at most 90.
- **A guard can be booked only if every day** is inside their weekly availability and does not overlap a `CONFIRMED` booking. One day off or one booked day rules them out. Pending, rejected and cancelled bookings do not block.
- **Availability rule** (`BookingCoverage` in the app, `bodyguard_covers` in the database): "11:59 PM" or midnight as closing time is the end of the day; an overnight working day runs into the next one; working hours that touch are joined.
- **Price:** days × daily hours × hourly rate. `admin_settings.minimum_booking_hours` is the minimum **per day**.
- The first shift must start in the future.
- **No availability set** (no day marked as working): the admin's `default_start_hour`–`default_end_hour` applies to every day (`20261214000003_default_availability_hours.sql`: `effective_availability`, used by the search and by `is_available_now`; `withDefaultHours` in the app). The guard sees a "set your availability" banner on the home screen, the company sees one on the guard's card and details. A guard therefore cannot block the whole week by unticking every day.
- **Available all the time** in the availability form ticks every day with 12:00 AM to 11:59 PM; it still has to be saved.

**Release order:** apply the migration before shipping the app.

## Schema

Migrations: `20261130000000_create_bookings_table.sql`, `…04_remove_ongoing_completed_booking_status.sql`, `…05_add_rejected_booking_status_and_reason.sql`, `…06_booking_customer_info_computed_field.sql`, `…07_booking_notifications_trigger.sql`, `20261202000001_bodyguards_available_for_slots.sql`, `20261210000001_add_timezone_to_bookings.sql`, `20261210000002_booking_expiry_in_booking_timezone.sql`, `20261210000018_…` (superseded), `20261210000019_booking_location_notification_types.sql`, `20261210000022_booking_location_shares.sql`, `20261210000023_location_share_links.sql`, `20261214000002_daily_booking_windows.sql`.

| Object | Notes |
|---|---|
| `public.bookings` | `customer_id` → `users.id`, `bodyguard_ids UUID[]` → `bodyguards.id`, `company_id` → `companies.id` (null for independent guards), pricing columns, `address`, `rejection_reason`, `cancellation_reason` / `cancelled_by` / `cancelled_at`. |
| `public.booking_slots` | One row per date/time window (`start_date`, `end_date`, `start_time`, `end_time`, `hours`, optional `bodyguard_id`). Cascades with the booking. |
| `public.booking_status` | `PENDING`, `CONFIRMED`, `REJECTED`, `CANCELLED`. There is no ongoing or completed status. |
| `is_completed(bookings)` | Computed field: `CONFIRMED` and every slot has ended in the booking's `timezone`. Select it by name (`is_completed`). |
| `customer_info(bookings)` | Computed field with the customer's `id`, `name`, `profile_image_url` for callers who cannot read `public.users` (guards, companies). |
| `bodyguards_available_for_slots(p_slots)` | RPC returning `SETOF public.bodyguards` who can work every slot in `p_slots` (`date`, `start_time`, `end_time`; an end before the start is the next day): inside `listing_availabilities` and no overlapping `CONFIRMED` booking. |
| `get_busy_periods(p_bodyguard_ids, p_start, p_end)` | RPC returning the `CONFIRMED` slot rows that overlap the range; used by the app before booking. |
| `trg_bookings_confirm_only_pending` | Only a `PENDING` booking can become `CONFIRMED`; a rejected, cancelled or expired one raises an error (`20261210000010_only_pending_bookings_can_be_confirmed.sql`). |
| `trg_bookings_confirmed_conflicts` | Trigger on `bookings` status → `CONFIRMED`: raises an error (`23P01`) if any slot overlaps an already-`CONFIRMED` booking for the same guard, and sets other overlapping `PENDING` bookings for those guards to `REJECTED`. |
| `public.booking_location_shares` | Live location sharing, one row per booking + guard. See [Live location sharing](#live-location-sharing). |

Blocking an account rejects the pending bookings between the two: see [user_blocks.md](user_blocks.md).

RLS: customers see their own bookings, guards see bookings that include them, companies see bookings with their `company_id` or their guards, admins (`is_admin()`) see all. The RLS policies still let admins update and delete bookings, but the admin panel does neither.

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
| `approved` | Tap opens the live map (**TODO**: map screen) | Banner "Sharing live location" with **Pause location sharing** |

The customer's **Track Live Location** button on the booking list card sends the same request. `SharedLocationScope` provides the cubit and handles results.

### Tracking screen

`BookingTrackingScreen` (`/booking-tracking/:id`, opened from "Track location" once the share is approved) shows a `flutter_map` map with OpenStreetMap tiles.

- `BookingTrackingCubit.start(bookingId)` loads the booking (names, photos) and then subscribes to `BookingRepository.watchLocationShares`, a realtime stream of that booking's `booking_location_shares` rows. Leaving the screen closes the cubit, which cancels the stream.
- Migration `20261210000024_booking_location_shares_realtime.sql` adds the table to the `supabase_realtime` publication.
- `TrackedPoint.collect` turns rows with a `lat`/`lng` into markers (guard photo), plus the customer's own device position from `DeviceLocationCubit`. Tapping a marker shows the name and "updated" time using the `timeAgo` extension.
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

### Notifications

Sent by the functions (once per request, not per row): `BOOKING_LOCATION_REQUESTED` to the provider (company user, or the guard users), `BOOKING_LOCATION_APPROVED` / `BOOKING_LOCATION_REJECTED` (with the reason) to the customer. Pausing sends nothing. Tapping opens the booking details (`data.booking_id`).

## Time zones

Slot dates and times are wall-clock values at the booking location. The apps show them as stored; do not convert them with `toLocal()` or `toUtc()`.

`bookings.timezone` holds the location's IANA name (e.g. `Europe/London`). `buildCreateBookingRequest` derives it from the booking coordinates (`lat_lng_to_timezone`, offline). Without a zone the database uses `Asia/Kolkata`, which also covers bookings made before this column. Unknown names are rejected, and only an admin can change the zone of an existing booking.

Completion, pending booking expiry and expiry reminders all use this zone. Still fixed to `Asia/Kolkata`: guard "available now" and promotion dates.

## Mobile app booking flows (`guardup/lib/features/booking/`)

Both use `BookingPeriodPicker` (`shared/widgets/booking/`) and show an ⓘ next to **Operative Rate** that opens the calculation (`BillingInfoButton`).

**One guard** (`GuardBookingScreen`, `/guard-booking`, `extra`: the guard). `BookingPeriodCubit` loads the guard's availability. On **Next** it calls `get_busy_periods`; if any day is outside the availability or already booked, a popup lists those days with the reason and nothing is created.

**Company**, two screens:

1. `CompanyBookingScreen` (`/company-booking`): company card, picker and `BookingLocationField`.
2. `CompanyGuardSelectionScreen` (`/company-guard-selection`): receives `CompanyGuardSelectionArgs` (company, period, address/coordinates, optional `initialBodyguard`), loads `BodyguardsBloc` with `BodyguardFilters(period: ...)` backed by `bodyguards_available_for_slots`, pre-selects `initialBodyguard` when listed (or notes that they are unavailable), and shows a sticky bar and payment summary sheet. Confirmed bookings are checked again before the booking is created.

Both flows create the booking (`BookingActionCubit`) **before** opening `PaymentSuccessScreen`, so the receipt shows the stored booking number, amount and date. There is no separate confirmation screen: **Go Back** leaves the receipt and the booking form(s), returning to where the booking was started.

`PaymentSuccessScreen` is shared by bookings, ads and the registration fee. `PaymentSuccessArgs` takes the `transaction` (`referenceType` + `referenceId`, optionally the `booking` or `promotion`), the paying `user`, and optionally `buttonText`, `nextRoute` and `nextExtra`. With a `nextRoute` the button reads **Next** and opens it; without one it reads **OK** and pops. Back is disabled.

## Admin panel (`guardup_admin/lib/features/bookings/`)

The admin only **views** bookings. The customer, guard or company creates, confirms, rejects and cancels them in the app. The admin panel makes no writes to bookings: `BookingRepository` throws on `addOrUpdate`, `updateMany`, `delete` and `deleteMany`.

- `BookingRepository` extends `BaseSupabaseRepository<BookingModel>`. `getPaginated` takes `BookingFilters` (status, party, search on `booking_number` / `address`). `getDetails` orders the slots and loads the assigned bodyguards from `bodyguard_ids`.
- `BookingsManagementScreen` (`/bookings`) has one tab per status. Each listing is a `bookingControllerProvider(BookingListKey)` instance, where the key is `(status, party)`.
- `BookingDetailsPanel` has no actions on the booking. It links to the customer, the company, each bodyguard (user details for a self-registered guard, the company-bodyguard panel otherwise) and, for a cancelled booking, the user who cancelled it.
- A confirmed booking with `is_completed = true` is shown as **Completed** (`BookingStatusChip`).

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
- `platform_commission_amount = taxable_amount × (platform_commission / 100)`
- Provider payout (guard or company) `= total_amount - tax_amount - platform_commission_amount` (`= taxable_amount - platform_commission_amount`)

Display per role:
- **Customer** (checkout, `BookingCard`, `BookingDetailScreen`): sees Base Amount (`subtotal_amount`), Discount (if any), Tax, and Total Amount (`total_amount`).
- **Guard / Company** (`BookingCard`, `BookingDetailScreen`): sees Base Amount (`subtotal_amount`), Discount (if any), `- Platform Commission`, and their net payout (`total_amount - tax_amount - platform_commission_amount`).
- **Admin** (`_FinancialSection` in `guardup_admin`): sees Base Amount, Discount (if any), Tax, Total Amount, Platform Gets (`platform_commission_amount`), and Bodyguard / Company Gets (provider payout).
