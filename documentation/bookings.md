# Bookings

A customer books one or more bodyguards, either independent guards or a company's guards, for one or more date/time slots.

## Schema

Migrations: `20261130000000_create_bookings_table.sql`, `…04_remove_ongoing_completed_booking_status.sql`, `…05_add_rejected_booking_status_and_reason.sql`, `…06_booking_customer_info_computed_field.sql`, `…07_booking_notifications_trigger.sql`.

| Object | Notes |
|---|---|
| `public.bookings` | `customer_id` → `users.id`, `bodyguard_ids UUID[]` → `bodyguards.id`, `company_id` → `companies.id` (null for independent guards), pricing columns, `address`, `rejection_reason`, `cancellation_reason` / `cancelled_by` / `cancelled_at`. |
| `public.booking_slots` | One row per date/time window (`start_date`, `end_date`, `start_time`, `end_time`, `hours`, optional `bodyguard_id`). Cascades with the booking. |
| `public.booking_status` | `PENDING`, `CONFIRMED`, `REJECTED`, `CANCELLED`. There is no ongoing or completed status. |
| `is_completed(bookings)` | Computed field: `CONFIRMED` and every slot has ended. Select it by name (`is_completed`). |
| `customer_info(bookings)` | Computed field with the customer's `id`, `name`, `profile_image_url` for callers who cannot read `public.users` (guards, companies). |

RLS: customers see their own bookings, guards see bookings that include them, companies see bookings with their `company_id` or their guards, admins (`is_admin()`) see and delete all.

## Admin panel (`guardup_admin/lib/features/bookings/`)

The admin only **views** bookings. The customer, guard or company creates, confirms, rejects and cancels them in the app. The only write the admin can make is deleting a booking from the listing.

- `BookingRepository` extends `BaseSupabaseRepository<BookingModel>`. `getPaginated` takes `BookingFilters` (status, party, search on `booking_number` / `address`). `getDetails` orders the slots and loads the assigned bodyguards from `bodyguard_ids`.
- `BookingsManagementScreen` (`/bookings`) has one tab per status. Each listing is a `bookingControllerProvider(BookingListKey)` instance, where the key is `(status, party)`.
- `BookingDetailsPanel` has no actions on the booking. It links to the customer, the company, each bodyguard (user details for a self-registered guard, the company-bodyguard panel otherwise) and, for a cancelled booking, the user who cancelled it.
- **Temporary:** the panel also has **Cancel Booking** (pending or confirmed and not completed; asks for a reason and stores the admin as `cancelled_by`) and **Delete Booking**, through `BookingActionController`. Every piece of this is marked `TODO(bookings): will remove this`.
- A confirmed booking with `is_completed = true` is shown as **Completed** (`BookingStatusChip`).

### "See Bookings" from a user's details

`UserDetailsScreen` shows **See Bookings** for customers, companies and guards. It opens `/bookings` with a `BookingPartyFilter` as the route `extra`:

| User role | Filter |
|---|---|
| Customer | `customer_id = users.id` |
| Company | `company_id = companies.id` |
| Guard | `bodyguard_ids @> {bodyguards.id}` |

The table shows the filter as a removable chip. Removing the chip shows all bookings again.
