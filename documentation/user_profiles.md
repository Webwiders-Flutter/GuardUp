# 🧩 GuardUp – Accounts and Role Profiles (users / companies / bodyguards)

How an account is split into its login data and its role profile, how a company
manages its own bodyguards, and how the apps read and write profiles.

Introduced by migrations `20261124000019_split_user_profiles.sql`,
`20261124000020_drop_legacy_user_profile_columns.sql` and
`20261124000021_bodyguard_verification_status.sql` (bodyguard verification). The per-column reference of
each table is in [user_profile_data.md](user_profile_data.md).

---

## 1. Why

Before, one `public.users` row held the account **and** every role's profile columns
(bodyguard rate / bio, company name / type …). A bodyguard therefore had to be a login
account, so a company could not add bodyguards of its own.

Now:

| Table | One row per | Holds |
|---|---|---|
| `users` | login account (customer, guard, company, admin) | identity, contact, role, status, review (`rejection_reason`), address, settings |
| `companies` | COMPANY account | company name, business email, type, company phone, years in operation |
| `bodyguards` | bodyguard | rate, rating, experience, bio, languages, certifications, `is_active`, verification `status` / `rejection_reason` |

`users.role` still says which profile an account has. The link lives on the profile
table (a real foreign key), so Postgres enforces it and PostgREST can join it.

```
users (role = COMPANY) 1 ──── 1 companies 1 ──── * bodyguards (user_id NULL)   company-managed
users (role = GUARD)   1 ──── 1 bodyguards (user_id set, company_id NULL)     self-registered
users (role = CUSTOMER / ADMIN)   no profile row
```

---

## 2. The Two Kinds of Bodyguard

| | Self-registered | Company-managed |
|---|---|---|
| `bodyguards.user_id` | the GUARD account | `NULL` (no login) |
| `bodyguards.company_id` | `NULL` | the company |
| Created by | `handle_new_user()` on signup | the company (Add Bodyguard) |
| Name, photo | copied from `users` (source of truth) | stored on `bodyguards` |
| Verification (`bodyguards.status`) | copied from `users.status`: approved together with the account | reviewed by an admin on its own (section 2a); `is_active` lets the company switch it off |
| Services / documents / availability rows | keyed by `user_id` | keyed by `bodyguard_id` |
| Deleted with | the account (`delete_user`) | the company deleting it, or the company account |

A company can only manage **its own company-managed** bodyguards. It cannot edit a
self-registered guard, even one that is visible to it.

### 2a. Verification of a company-managed bodyguard

`bodyguards.status` uses the same `user_status` values as accounts.

```
company adds it ──► INCOMPLETE ──(company submits on the Documents step)──► PENDING_APPROVAL
                                                                               │
                         admin approves (all documents APPROVED) ◄─────────────┤
                                     │                                         │
                                  ACTIVE   (never blocked)           admin rejects (reason)
                                                                       or a document is rejected
                                                                               │
                         company edits / re-uploads and resubmits ◄──── REJECTED
```

- The company can only move `INCOMPLETE` / `REJECTED` → `PENDING_APPROVAL`; approving
  and rejecting are admin-only (`guard_profile_ownership()`), and it can never set the
  rejection reason.
- A company-managed bodyguard is **never blocked** (migration `20261124000023`,
  `prevent_company_bodyguard_block()`): an admin approves, rejects or deletes it, and the
  company can switch it off (`is_active`). Blocking stays for login accounts, including
  self-registered guards. A row blocked before that migration keeps `BLOCKED` until it is
  unblocked or deleted; it cannot be blocked again.
- `enforce_bodyguard_review_rules()` applies the account rules: approve only from
  `PENDING_APPROVAL` / `REJECTED` with every document `APPROVED` (clears the reason);
  reject only while under review, with a reason unless a document is rejected.
- Documents follow the account flow: reviewable only while the bodyguard is
  `PENDING_APPROVAL` / `REJECTED` (approval also while `ACTIVE`); a rejected document rejects the bodyguard; a
  re-uploaded (or approved) rejected document sends it back to `PENDING_APPROVAL` once
  no document is still rejected.
- Only `ACTIVE` bodyguards are listed to customers (`is_bodyguard_listed`).
- Notifications (in-app + push, no email; existing types, `data.event` and
  `data.bodyguard_id` identify the bodyguard):

  | Change | To | Type | Title |
  |---|---|---|---|
  | → `PENDING_APPROVAL` | all admins | `NEW_USER_REGISTRATION` | New bodyguard to review: {name} |
  | → `ACTIVE` (approved) | the company | `ACCOUNT_APPROVED` | Bodyguard approved |
  | → `REJECTED` | the company | `ACCOUNT_REJECTED` | Bodyguard not approved (reason or rejected documents) |
  | deleted by an admin | the company | `ACCOUNT_DELETED` | Bodyguard removed |

  `data.user_id` is the company account and `data.bodyguard_id` the bodyguard. Opening
  the notification opens the bodyguard (admin: its review panel; company app: its details,
  or the bodyguards list once deleted). See "Opening a notification" in
  [notifications_and_user_lifecycle.md](notifications_and_user_lifecycle.md).

Bodyguards a company added before migration `20261124000021` were set to
`PENDING_APPROVAL`, so an admin reviews them once.

**Deleting** (migration `20261124000022`): an admin can delete a company-managed
bodyguard; its services, documents and availability go with it (ON DELETE CASCADE).
`notify_company_on_bodyguard_deleted()` (AFTER DELETE on `bodyguards`) notifies the
company (`ACCOUNT_DELETED`, title "Bodyguard removed", `data.event = BODYGUARD_DELETED`).
It does not notify when the company deletes its own bodyguard, or when the company
account itself is removed.

#### Admin panel

Company-managed bodyguards have their own listing, separate from the Bodyguards
(GUARD accounts) listing: sidebar **Users → Company Bodyguards**, routes
`/users/company-bodyguards/<pending|verified|rejected>`
(`features/company_bodyguards` in `guardup_admin`). Each row shows the bodyguard, its
company (opens the company's details), phone, rate and status. Opening a row shows the
review panel; it is also opened from the company's details (Company Bodyguards
section).

The review flow matches an account's review on the user details screen, without
block / unblock (only approve, reject and delete):

| Status | Profile actions | Documents |
|---|---|---|
| `PENDING_APPROVAL` | Approve (enabled once every document is approved), Reject (reason) | approve / reject each |
| `REJECTED` | none; the company fixes and resubmits (the listing row can Delete) | approve / reject each |
| `ACTIVE` | Delete | approve each |
| `INCOMPLETE` | none (not submitted yet) | read-only |

The database enforces these rules (above), so the panel only mirrors them.

### Identity sync (self-registered)

`users` stays the source of truth for a self-registered bodyguard's `name`,
`profile_image_url`, and verification (`status`, `rejection_reason`):

- `trg_bodyguards_sync_identity` (BEFORE INSERT / UPDATE on `bodyguards`) copies them
  from `users` on every write, so they can never drift.
- `trg_users_push_identity_to_bodyguard` (AFTER UPDATE on `users`) touches the bodyguard
  row when they change, which runs the copy.

Contact and demographic details (`phone_number`, `gender`) stay private on `users` and are not stored on `bodyguards`.

---

## 3. Child Tables: Exactly One Owner

`user_services`, `user_availabilities` and `user_documents` have a `user_id` **and** a
`bodyguard_id` column. A CHECK constraint requires exactly one of them:

| Row belongs to | Column set |
|---|---|
| A login account (customer, guard, company) | `user_id` (unchanged from before) |
| A company-managed bodyguard | `bodyguard_id` |

So everything that already worked for login accounts (the review flow, the RPCs,
both apps) still uses `user_id` unchanged. Unique constraints exist for both owners,
e.g. `UNIQUE (bodyguard_id, day_of_week)`, so upserts work with
`on_conflict=bodyguard_id,day_of_week`.

`user_bank_accounts`, `user_devices`, `notifications` and `contact_us` only ever
belong to a login account (`user_id`).

---

## 4. Who Can Read and Write (RLS)

Helpers (SECURITY DEFINER, so policies never recurse into `users` RLS):

| Function | Returns |
|---|---|
| `my_company_id()` | `companies.id` of the signed-in COMPANY account |
| `is_account_active(user_id)` | the account exists and is `ACTIVE` |
| `can_manage_bodyguard(bodyguard_id)` | the caller is the company of this company-managed bodyguard |
| `is_bodyguard_listed(bodyguard_id)` | `is_active`, `status = ACTIVE`, and its account (own or company's) is `ACTIVE` |

| Table | Read | Write |
|---|---|---|
| `companies` | owner, admins, everyone when the company account is `ACTIVE` | owner updates; insert only by the owner (repairs a missing row) or admins |
| `bodyguards` | owner, its company, admins, everyone when listed | owner (self-registered), its company (company-managed), admins. Only an **`ACTIVE`** company can add bodyguards. Delete: its company or admins |
| `user_services` / `user_availabilities` | public (unchanged) | + the company for its bodyguards' rows |
| `user_documents` | + the company for its bodyguards' rows | + the company for its bodyguards' rows; every company write leaves the document `PENDING` |

Protected columns (`guard_profile_ownership()`, client writes only; admins, triggers
and SECURITY DEFINER functions are not affected):

- `user_id` (both tables) and `company_id` (bodyguards) cannot be changed.
- `bodyguards.rating` and `review_count` come from reviews: forced to `0` on insert, cannot be changed by the client. See [reviews.md](reviews.md).

### Documents of a company-managed bodyguard

Reviewed like an account's documents, against `bodyguards.status` instead of
`users.status` (section 2a). The cascade triggers update the bodyguard row.

---

## 5. Reading a Profile: `public.user_profiles`

A read-only view with one row per account, flattening the account and its profile
with the **same column names the apps used before the split** (`company_name`,
`hourly_rate`, …), plus `company_id` and `bodyguard_id`.

- `security_invoker = true`: the caller's RLS applies (own row; everything for admins).
- `hourly_rate`, `rating` and `experience_years` fall back to `0` like the old `users`
  defaults. `experience_years` is the bodyguard's or, for a company, the company's.
- **Neither app reads the view any more.** Both read `users` with the profile tables
  embedded (section 6).
- `company` / `bodyguard` columns hold the whole profile row as JSON (or `NULL`), for
  typed models (admin panel).
- Write to the base tables, never the view.

---

## 6. Apps

### Mobile app (`guardup`)

| Piece | Role |
|---|---|
| `UserRepository.getProfile` | reads `users` with the bodyguard / company row, availability, services, documents and current membership embedded, as a `UserModel` |
| `UserRepository.watchProfile` | the same as a stream: realtime on the account and its related rows, re-read on every change |
| `UserRepository.updateAccount` | writes account columns to `users` (`UserAccountRequest`) |
| `BodyguardRepository.upsertForAccount` / `updateForOwner`, `CompanyRepository.upsertForAccount` | write the role's columns to `bodyguards` / `companies` |
| `BodyguardRepository` | also company-managed bodyguards: list (paginated, search), get, create / update, delete, services (`set_bodyguard_services`) |
| `CompanyBodyguardsBloc` | the company's bodyguard list (All Bodyguards screen, home roster; shimmer skeleton while loading) |
| `BodyguardRepository.submitForReview` | `INCOMPLETE` / `REJECTED` → `PENDING_APPROVAL`, called when the company finishes the Documents step |
| `UserDocumentsRepository` | `getFor(owner)` / `upload(owner:)`; the `RecordOwner` is the account or a company-managed bodyguard |

Company flow: **All Bodyguards → Add / Edit** (`BodyGuardCompleteProfileScreen` with
the bodyguard as `extra`) **→ Documents** (`BodyGuardUploadDocumentsScreen`) **→ back
to the list**. Files go to `<company user id>/bodyguards/<bodyguard id>/…` in the
`documents` bucket (avatars: `<company user id>/bodyguards/…` in `avatars`), because
the storage policies require the signed-in user as the first folder. The company's own
account, status and logo are never touched by this flow.

The company sees each bodyguard's verification on its card (pending / rejected with
the reason / blocked), and the rejection reason on the edit screen.

### Listings and filters (mobile app)

Who can be listed is decided by RLS (`is_bodyguard_listed`, and `companies` readable
when the account is `ACTIVE`). The app narrows that with typed filters; each list is a
`PaginatedBloc` over one repository query, so filters, search and the exact count stay
in one request.

`public.users` is readable only by its owner and admins. A customer's PostgREST embed
of `users` is therefore always empty, and an `!inner` join to it removes every row (that
is why companies did not show to customers). Migration
`20261126000002_listing_computed_fields.sql` adds read-only functions instead:

| Function | Kind | Returns |
|---|---|---|
| `account_status(companies)` | computed field, `SECURITY DEFINER` | `users.status` of the company account (only the status, only for company rows the caller can already read) |
| `confirmed_bookings(companies)` | computed field, `SECURITY DEFINER` | count of `CONFIRMED` + `COMPLETED` bookings of the company (migration `20261218000000_confirmed_bookings_include_completed.sql`) (customers cannot read `bookings`); the app shows it bucketed: `0`-`9`, `10+`, … `100+`, `150+`, … `1k+` |
| `listing_services(bodyguards)` | computed relationship | `user_services` rows by `bodyguard_id` (company-managed) **or** `user_id` (self-registered) |
| `listing_availabilities(bodyguards)` | computed relationship | the same for `user_availabilities` |

Companies (`CompanyRepository.getPaginated`, `CompanyFilters`):

| Filter | Query |
|---|---|
| `statuses` | `account_status=in.(…)`; customers use `[ACTIVE]` |
| `excludeBlocked` | `is_blocked_for_me=eq.false`; customer presets (see [user_blocks.md](user_blocks.md)) |

Bodyguards (`BodyguardRepository.getPaginated`, `BodyguardFilters`):

| Filter | Query |
|---|---|
| `statuses` | `status=in.(…)` |
| `ownership` | `solo` → `company_id IS NULL` (registered without a company); `companyManaged` → `user_id IS NULL` |
| `companyIds` | `company_id=in.(…)`, any of several companies (a non-UUID id → empty page, no request) |
| `minHourlyRate` / `maxHourlyRate` | `hourly_rate` `gte` / `lte` |
| `minRating` | `rating=gte.…` |
| `serviceIds` | `listing_services!inner(service_id)` with `service_id=in.(…)` (offers any of them) |
| `availability` | today's row of `listing_availabilities!inner` (`day_of_week`, `is_available`) |
| `excludeBlocked` | `is_blocked_for_me=eq.false`; customer presets (see [user_blocks.md](user_blocks.md)) |
| `savedOnly` | `is_saved=eq.true` (computed field; the signed-in customer's My Guards, see [saved_guards.md](saved_guards.md)) |
| search text | `name` or `address` (service area) `ilike %text%` |
| `period` | `bodyguards_available_for_slots(p_slots)` RPC, one slot per day: guards who can work every day and have no overlapping `CONFIRMED` booking |

Order (`BodyguardFilters.sort`, `BodyguardSort`), with `id` as the last tie-breaker so
pages stay stable:

| Sort | `order` | Used by |
|---|---|---|
| `newest` | `created_at.desc` (repository default) | rosters, My Guards |
| `recommended` | `is_featured.desc, rating.desc, distance_km.asc.nullslast` | customer home, All Bodyguards, company tab |
| `nearest` | `distance_km.asc.nullslast, is_featured.desc, rating.desc` | search with a service area |

`distance_km(bodyguards)` (migration `20261201000017`) is the distance in km from the
bodyguard's service area (`bodyguards.latitude` / `longitude`) to
`BodyguardFilters.origin`. PostgREST computed fields cannot take arguments, so the
origin is sent as the request header `x-search-origin: <lat>,<lng>`
(`ApiHeaders.searchOrigin`) and read from `request.headers`. Without an origin, or
when a bodyguard has no coordinates, the value is `NULL` and sorts last.

The origin is:

- **a chosen service area**: Search Bodyguards → location field
  (`ServiceAreaSearchField`, a place search that returns coordinates).
  `BodyguardFilters.withArea(place)` sets `area`, `origin` and `sort: nearest`.
  This is a sort, not a filter: no bodyguard is excluded by distance.
- **otherwise the customer's position** from `DeviceLocationCubit` (device GPS,
  or the network / IP position when permission is refused; see
  [location_service.md](location_service.md#customer-position)).
  `CustomerOriginListener` sets it on the screen's `BodyguardsBloc` when it
  resolves, and the list waits for it (skeleton) before its first load.

The old free-text `address` filter (`address ILIKE`) was removed. The
`bodyguards.latest_lat` / `latest_lng` columns were dropped (`20261201000017`); they
were never used.

Customer defaults: companies `[ACTIVE]`; bodyguards `[ACTIVE]` **solo** guards on both
the home screen and the All Bodyguards "Solo" tab. Company-managed bodyguards are listed
through their company (company details tab, booking) and on the company's own roster.

Gender is not a filter: `bodyguards.gender` was dropped (`20261124000024`) and
`users.gender` is not readable by customers.

### Admin panel (`guardup_admin`)

- The users list and search read `users` with a small part of the company / bodyguard row
  embedded. Search covers `users` columns only: name, email, phone and id.
- Separate models: `UserModel` (account, every role) with `CompanyModel? company` and
  `BodyguardModel? bodyguard`. A customer has no profile table, so the account is the
  customer.
- User details read `users` with `company:companies!companies_user_id_fkey(*)` and
  `bodyguard:bodyguards!bodyguards_user_id_fkey(*)`; the list embeds only a few
  columns. The FK hints are required: the child tables also link `users` to
  `bodyguards`, so PostgREST would otherwise report several relationships.
- A company's details show **Company Bodyguards** (`CompanyBodyguardsRepository`,
  `companyBodyguardsProvider`), awaiting review first. **Review** opens a side panel:
  profile, availability, documents (approve / reject each), then approve / reject the
  bodyguard, or block / unblock an approved one (`CompanyBodyguardReviewController`).
- Status changes on accounts (block / unblock / review) write `users` and re-read the account.

---

## 7. RPCs

| RPC | Who | Does |
|---|---|---|
| `set_user_services(p_user_id, p_service_ids)` | the account itself | unchanged |
| `set_bodyguard_services(p_bodyguard_id, p_service_ids)` | the managing company, admins | replaces a company-managed bodyguard's services in one transaction (duplicates ignored) |

---

## 8. Deploying

1. Apply `20261124000019` (creates and backfills the new tables, switches triggers).
   Old app builds still run (the legacy `users` columns still exist), but their profile
   edits land in those legacy columns, which nothing reads any more. Keep this window short.
2. Release the app and admin panel updates.
3. Apply `20261124000020` (drops the legacy `users` columns). From here on an old app
   build that writes e.g. `users.hourly_rate` gets an error.

If no old builds are in use, both migrations can be applied together before the release.

`20261124000021` (bodyguard verification) does not depend on `20261124000020` and can be
applied before or after it, but before releasing apps that read `bodyguards.status`.
