# Company booking: split into "pick slots" and "pick guards"

Status: **historical plan**. The two screens exist; the slot selection it describes was replaced by a date range with daily hours, see [bookings.md](bookings.md).

## 1. Problem

`CompanyBookingScreen` puts everything on one scrolling page:

- the company card
- the slot selector
- the location field
- search
- the bodyguard list with checkboxes
- the payment summary

When a company has many guards, the list makes the page very long and the slot selector gets lost. The list is also a `shrinkWrap` list inside a `SingleChildScrollView`, which is slow with many items.

The slot selector is also tied to the selected guards. Changing the guard selection clears the slots and reloads the booked slots.

## 2. Target flow

The individual guard flow (`GuardBookingScreen`) does not change. The company flow becomes two screens:

```
CompanyBookingScreen                 CompanyGuardSelectionScreen
(when + where)            ── Next ─▶ (who)
- company card                       - slot summary ("3 slots · 9 hrs", Edit)
- slot selector, 00:00–24:00         - search + filters
- location field                     - guards free for EVERY slot (checkbox)
                                     - sticky bar: count, total, Book
                                               │
                                               ▼
                                     PaymentSuccessScreen
```

## 3. Business rules (agreed)

| Rule | Decision |
|---|---|
| Which guards appear on screen 2 | Only guards available for **every** selected slot. |
| What blocks a guard | Only bookings with status `CONFIRMED`. `PENDING`, `REJECTED` and `CANCELLED` bookings do not block a guard. |
| Slot hours | Start between 00:00 and 23:00 and end by 24:00 on the same day. No slot crosses midnight. |
| Booking shape | One booking: every selected guard is booked for every selected slot. This is how `buildCreateBookingRequest` already works. |

## 4. Open decisions

Each has a proposed default. The plan below assumes the default unless the decision changes.

| # | Question | Proposed default |
|---|---|---|
| D1 | Two `PENDING` bookings can overlap for the same guard. When the company confirms one, what happens to the other? | Automatically reject the other overlapping pending bookings (`REJECTED`, with a reason). Also add a check in the database when a booking is confirmed, so a guard can never have two overlapping `CONFIRMED` slots. |
| D2 | Must the guard's weekly schedule (`user_availabilities`) cover the slot, or only be free of confirmed bookings? | The schedule must cover the slot, **and** the guard must have no confirmed overlap. Company-managed guards start with every day set to unavailable (`seedDefaults`), so screen 2's empty state should say so. |
| D3 | The flow was opened from a guard's profile (`initialBodyguard`), but that guard isn't free for the chosen slots. | Show a note on screen 2: "*{name}* isn't available for these slots". Pre-select the guard when they are available. |
| D4 | Late start hours can't fit `minimumBookingHours` before 24:00. | Disable start hours that can't fit the minimum. |

## 5. Implementation

The work is done bottom-up, in the order of the sections below.

### 5.1 Database: new migration

`supabase/migrations/<timestamp>_bodyguards_available_for_slots.sql`

```sql
-- p_slots: [{"date":"2026-12-05","start_time":"10:00:00","end_time":"14:00:00"}, ...]
CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(p_slots jsonb)
RETURNS SETOF public.bodyguards
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE NOT EXISTS (
    SELECT 1
    FROM jsonb_to_recordset(p_slots) AS s(date date, start_time time, end_time time)
    WHERE
      -- (D2) weekly schedule must cover the slot
      NOT EXISTS (
        SELECT 1 FROM public.listing_availabilities(g) a
        WHERE a.day_of_week = <weekday of s.date>
          AND a.is_available
          AND a.from_time <= s.start_time AND a.to_time >= s.end_time
      )
      -- no CONFIRMED booking overlapping the slot
      OR EXISTS (
        SELECT 1
        FROM public.booking_slots bs
        JOIN public.bookings b ON b.id = bs.booking_id
        WHERE b.status = 'CONFIRMED'
          AND bs.bodyguard_id = g.id
          AND bs.start_date <= s.date AND bs.end_date >= s.date
          AND bs.start_time < s.end_time AND bs.end_time > s.start_time
      )
  );
$$;
REVOKE ALL ON FUNCTION public.bodyguards_available_for_slots(jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.bodyguards_available_for_slots(jsonb) TO authenticated, service_role;
```

- The SQL above is only a sketch. Match the real `user_availabilities` columns and types and the weekday mapping, and reuse `slot_covers_time` where it fits (see `20261126000004_bodyguard_is_available_now.sql`).
- The function returns `SETOF bodyguards`, so PostgREST can apply the usual `select`, filters, ordering, range and count on top. Computed fields (`listing_*`, `distance_km`, `is_saved`) keep working.
- **D1:** add a trigger on `bookings` for status changes to `CONFIRMED`. The trigger:
  - raises an error if any of the booking's slots overlap an already `CONFIRMED` slot for the same guard;
  - sets other overlapping `PENDING` bookings for those guards to `REJECTED`, with a reason.

### 5.2 Constants

- Add `DatabaseFunctions.bodyguardsAvailableForSlots`.
- Add any new payload keys to `JsonKeys` (`date`, `start_time`, `end_time` if missing).

### 5.3 Models

- Add `features/booking/data/models/booking_slot_window.model.dart` with fields `date`, `startTime` and `endTime`, and `toJson` matching `p_slots`. It is a data model, so filters do not depend on the UI-only `shared/widgets/booking/booking_slot_draft.dart`.
- Add `BookingSlotDraft.toWindow()`, or an extension, to convert a draft slot to a window.
- Fix `BookingSlotDraft.endTime`. It must not wrap past 24:00. Represent 24:00 as `end_time = '24:00:00'`, or cap at `23:59:59`. Pick whichever satisfies the `booking_slots_end_after_start` check, and use the same choice in the SQL.

### 5.4 `BodyguardFilters`

- Add a new field `final List<BookingSlotWindow>? slots;`.
- Add it to `copyWith` (using the sentinel), `props` and `hasActiveFilters`. Leave it out of `hasUserFilters`, because it is a baseline filter, not one the user sets.

### 5.5 `BodyguardRepository.getPaginated`

- If `filters.slots` is not empty, build the base query with `client.rpc(DatabaseFunctions.bodyguardsAvailableForSlots, params: {...}).select(<listing select>)`. Otherwise keep `from(DatabaseTables.bodyguards)`.
- `_applyFilters` and `_ordered` stay unchanged and apply to both.
- Update the method doc comment.

### 5.6 `BookingSlotSelector`: open mode

- Add a parameter, e.g. `bool openSchedule = false`. When it is true:
  - the range is 00:00–24:00, not the 10–19 fallback;
  - availability intersection and booked-slot subtraction are skipped (no guards have been chosen yet), but slots drafted in this session still can't overlap each other;
  - **D4:** start hours that can't fit `minimumBookingHours` before 24:00 are disabled.
- With the default value, `GuardBookingScreen` behaves exactly as it does today.

### 5.7 Screen 1: `CompanyBookingScreen` (slim it down)

- Keep the company card, `BookingSlotSelector(openSchedule: true)` and `BookingLocationField`.
- Remove the search, guard list, payment summary, `BodyguardsBloc`, `BookedSlotsCubit` and the selected-guards notifier.
- **Next:** require at least one slot and an address, then `context.push(CompanyGuardSelectionScreen.route, extra: CompanyGuardSelectionArgs(...))`.

### 5.8 Screen 2: `CompanyGuardSelectionScreen` (new)

`features/booking/presentation/screens/company_guard_selection.screen.dart`

- Typed args `CompanyGuardSelectionArgs`:
  - `company`
  - `List<BookingSlotDraft> slots`
  - `address`, `latitude`, `longitude`
  - `BodyGuardModel? initialBodyguard`
- Bloc: `BodyguardsBloc` with `BodyguardFilters(companyId, ownership: companyManaged, statuses: [active], excludeExpiredDocuments: true, slots: ...)`.
- Layout:
  - Slot summary card at the top: number of slots, total hours and the dates. **Edit** pops back to screen 1, which still holds the slots.
  - Search field with debounce, as in the current screen. Add a filter button if we want the rate and rating filters here too.
  - `AppPagination.list` of `BodyGuardCard`s with checkboxes. It is the screen's own scroll view, not `shrinkWrap`.
  - Sticky bottom bar: "*N* guards selected · total", and a **Book** button. Tapping the total, or Book, shows the payment summary as an `AppPopup` or bottom sheet before continuing. Move `_buildPaymentSummaryCard` here.
- **Book** reuses the current `_handleNext` logic: `buildCreateBookingRequest`, then `PaymentSuccessScreen`.
- States:
  - loading: skeleton;
  - error: `AppStateView` with `context.apiErrorText`;
  - empty: "No guards are free for all selected slots", with an **Edit slots** action.
- **D3:** pre-select `initialBodyguard` if they appear in the results. If they are missing after the first page loads, show the note.
- Register the route in `app/routes/app_router.dart`.

### 5.9 Entry points

These keep pushing `CompanyBookingScreen.route` and need no change:

- `bodyguards_list.screen.dart`
- `customer_home.screen.dart`
- `guard_detail.screen.dart`
- `booking_action_helper.dart` (rebook)

### 5.10 Strings

Add the new strings to `lib/l10n/app_en.arb`, then run `flutter gen-l10n`:

- slot summary
- empty state
- guard-unavailable note
- selected count
- Book

While moving the code, also move the hard-coded `'Operative Rate (...)'` and `'Tax (...)'` strings into the `.arb` file.

### 5.11 Tests

- `BodyguardFilters`: check `copyWith`, `props` and the `slots` sentinel.
- `BodyguardsBloc`: check that it loads with `slots` set, using a mocked repository.
- `BookingSlotDraft`: check that `endTime` doesn't wrap past midnight.

### 5.12 Docs

- `documentation/bookings.md`: describe the two-step company flow and the confirm rule (D1).
- `documentation/user_profiles.md` ("Listings and filters"): add the `slots` filter and `bodyguards_available_for_slots`.
- `documentation/README.md`: add a link if a new doc is created.

## 6. Gate

From `guardup/`:

```bash
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
dart format <touched files>
flutter analyze
flutter test
```

Also run the mobile audits in `AGENTS.md` §5. Apply the migration to a dev database and check:

- a guard with a `CONFIRMED` overlap is hidden on screen 2;
- a guard with only a `PENDING` overlap is shown;
- a guard whose schedule doesn't cover a slot is hidden;
- confirming a second overlapping booking fails, or rejects the other one, depending on D1.

## 7. Out of scope

- Overnight slots that cross midnight.
- Choosing different guards for different slots in one booking.
- Changes to the individual guard flow.
