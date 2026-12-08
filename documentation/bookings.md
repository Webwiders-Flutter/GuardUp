# Bookings

A customer books one or more bodyguards, either independent guards or a company's guards, for one or more date/time slots.

## Schema

Migrations: `20261130000000_create_bookings_table.sql`, `…04_remove_ongoing_completed_booking_status.sql`, `…05_add_rejected_booking_status_and_reason.sql`, `…06_booking_customer_info_computed_field.sql`, `…07_booking_notifications_trigger.sql`, `20261202000001_bodyguards_available_for_slots.sql`, `20261210000001_add_timezone_to_bookings.sql`, `20261210000002_booking_expiry_in_booking_timezone.sql`.

| Object | Notes |
|---|---|
| `public.bookings` | `customer_id` → `users.id`, `bodyguard_ids UUID[]` → `bodyguards.id`, `company_id` → `companies.id` (null for independent guards), pricing columns, `address`, `rejection_reason`, `cancellation_reason` / `cancelled_by` / `cancelled_at`. |
| `public.booking_slots` | One row per date/time window (`start_date`, `end_date`, `start_time`, `end_time`, `hours`, optional `bodyguard_id`). Cascades with the booking. |
| `public.booking_status` | `PENDING`, `CONFIRMED`, `REJECTED`, `CANCELLED`. There is no ongoing or completed status. |
| `is_completed(bookings)` | Computed field: `CONFIRMED` and every slot has ended in the booking's `timezone`. Select it by name (`is_completed`). |
| `customer_info(bookings)` | Computed field with the customer's `id`, `name`, `profile_image_url` for callers who cannot read `public.users` (guards, companies). |
| `bodyguards_available_for_slots(p_slots)` | RPC returning `SETOF public.bodyguards` whose weekly schedule (`listing_availabilities`) covers every slot in `p_slots` and who have no overlapping `CONFIRMED` booking. |
| `trg_bookings_confirm_only_pending` | Only a `PENDING` booking can become `CONFIRMED`; a rejected, cancelled or expired one raises an error (`20261210000010_only_pending_bookings_can_be_confirmed.sql`). |
| `trg_bookings_confirmed_conflicts` | Trigger on `bookings` status → `CONFIRMED`: raises an error (`23P01`) if any slot overlaps an already-`CONFIRMED` booking for the same guard, and sets other overlapping `PENDING` bookings for those guards to `REJECTED`. |

Blocking an account rejects the pending bookings between the two: see [user_blocks.md](user_blocks.md).

RLS: customers see their own bookings, guards see bookings that include them, companies see bookings with their `company_id` or their guards, admins (`is_admin()`) see all. The RLS policies still let admins update and delete bookings, but the admin panel does neither.

## Time zones

Slot dates and times are wall-clock values at the booking location. The apps show them as stored; do not convert them with `toLocal()` or `toUtc()`.

`bookings.timezone` holds the location's IANA name (e.g. `Europe/London`). `buildCreateBookingRequest` derives it from the booking coordinates (`lat_lng_to_timezone`, offline). Without a zone the database uses `Asia/Kolkata`, which also covers bookings made before this column. Unknown names are rejected, and only an admin can change the zone of an existing booking.

Completion, pending booking expiry and expiry reminders all use this zone. Still fixed to `Asia/Kolkata`: guard "available now" and promotion dates.

## Mobile app company booking flow (`guardup/lib/features/booking/`)

Company bookings are split into two screens:

1. `CompanyBookingScreen` (`/company-booking`): shows the company card, `BookingSlotSelector(openSchedule: true)` (00:00–24:00 without guard intersection, disabling start hours that cannot fit `minimumBookingHours` before midnight), and `BookingLocationField`.
2. `CompanyGuardSelectionScreen` (`/company-guard-selection`): receives `CompanyGuardSelectionArgs` (company, slots, address/coordinates, optional `initialBodyguard`), loads `BodyguardsBloc` with `BodyguardFilters(slots: ...)` backed by `bodyguards_available_for_slots`, pre-selects `initialBodyguard` when available (or shows a note if unavailable for those slots), and shows a sticky bar + payment summary sheet before proceeding to `PaymentSuccessScreen`.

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
