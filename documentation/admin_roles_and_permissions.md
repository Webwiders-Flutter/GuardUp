# Admin roles and permissions (sub-admins)

The super admin (`users.role = 'ADMIN'`) can create **sub-admins** (`role = 'SUBADMIN'`) and give each one a **role** made of permissions. Migrations: `20261219000000` to `20261219000003`, `20261222000001` and `20261222000002`.

## Model

| Thing | Meaning |
|---|---|
| `ADMIN` | Super admin. Can do everything. `is_admin()` still means "super admin only". |
| `SUBADMIN` | Admin-panel user with limited access. Must have `users.admin_role_id`. |
| `admin_roles` | Roles the super admin creates (name unique ignoring case, description). |
| `permissions` | One row per grant: `resource` + `action`, aimed at either `role` (a `user_role`, for all users of that type) or `admin_role_id` (exactly one, CHECK). |
| `users.admin_role_id` | The single role of a sub-admin. Only allowed when `role = 'SUBADMIN'`. |

Resources: DASHBOARD, USERS, BOOKINGS, TRANSACTIONS, REPORTS, REVIEWS, PROMOTIONS, SERVICES, DOCUMENT_TYPES, MEMBERSHIP_PLANS, LEGAL_CONTENT, NOTIFICATIONS, SUPPORT, SETTINGS, PROFILE, WITHDRAWALS. Actions: READ, CREATE, UPDATE, DELETE. The panel only offers the actions that make sense per resource (`PermissionResource.actions`); anything other than READ requires READ.

## Database

- `has_permission(resource, action)`: the one check used by RLS and RPCs. Service role and ADMIN always pass; a SUBADMIN passes only when ACTIVE and a grant matches its `admin_role_id` or its `role`.
- `has_any_permission(action)`, `is_staff()`.
- Migration `…02` rewrites every policy that called `is_admin()` into `has_permission(<resource>, <action>)` (table to resource map is in the migration header) and patches the admin-only functions. A `FOR ALL` policy is split into four. At the end it prints a NOTICE with what still uses `is_admin()` (super-admin only on purpose: `user_devices`, `saved`, Ask GuardUp, role and sub-admin management).
- RPCs (super admin only): `save_admin_role`, `delete_admin_role` (refused while assigned), `assign_admin_role`. `get_my_admin_session()` returns the caller's role and permissions (error 42501 for non-staff or blocked users).
- `guard_user_status_and_role()`: nobody changes `role` / `admin_role_id` directly; only the super admin changes ADMIN/SUBADMIN rows; others need USERS UPDATE.

## Edge Function `manage-subadmin`

Super admin only (`authorizeSuperAdmin`). Actions: `create` (auth user + users row; super admin supplies the password), `update`, `deactivate` (BLOCKED + auth ban), `reactivate`, `delete` (soft delete: status DELETED, auth user removed, row kept). `update` can also change the login email (Supabase Auth, no confirmation; `public.users.email` follows through a trigger). Works on SUBADMIN targets only. Sends the emails below. Sub-admins are exempt from the customer lifecycle emails and notifications.

## Admin app (`features/admin_access`)

- `adminSessionControllerProvider` loads the session after sign-in and refreshes every 5 minutes (`AppDurations.sessionRefresh`). RLS enforces changes immediately; the UI catches up on refresh.
- `AdminNavigation.isAllowed / visibleSections / homeFor` drive the sidebar, command palette and the router redirect.
- Buttons: `ref.can(PermissionResource.x, PermissionAction.y)` or `PermissionGate`.
- Screens: Admin Roles (`/admin-roles`) and Sub Admins (`/sub-admins`), super admin only.

## My Account (PROFILE)

`PROFILE` controls the sub-admin's own account page: READ opens My Account (the page, the sidebar entry and the account-menu item are hidden without it), UPDATE lets them change their own name, email and phone (without it the fields are read-only). Changing the password stays available on the page. Super admin always has it. Migrations `20261222000001` (enum value) and `20261222000002` (backfills READ + UPDATE on every existing role, and extends `guard_user_status_and_role()` so a sub-admin cannot change their own name, email or phone without PROFILE/UPDATE).

The login email lives in Supabase Auth. The admin panel changes it with `auth.updateUser(email)` (Supabase may require the confirmation link, the panel says so) and trigger `on_auth_user_email_changed` copies the new email to `public.users.email`. The panel never writes `users.email` itself.

## Settings tabs

Each Settings tab follows the permission of its area (`SettingsSectionPermissionX.resource`), on top of the Settings permission itself:

| Tab | Also needs |
|---|---|
| Fees & Taxes, Withdrawals | TRANSACTIONS (Edit to change) |
| Bookings | BOOKINGS (Edit to change) |
| Documents | DOCUMENT_TYPES |
| Support | SUPPORT |
| Maintenance, Mobile Apps | Settings only |
| Ask GuardUp | super admin only |

A tab the role cannot read is hidden; one it can read but not edit is shown read-only. The database enforces the same rule: migration `20261219000003` adds a trigger on `admin_settings` that refuses a change to a tab's columns without UPDATE on its resource.

## Dashboard and detail screens

- Each dashboard card (Users, Bookings, Advertisements, Transactions) is built, and fetched, only with READ on its resource.
- Detail screens hide links and sections the role cannot read: e.g. a booking hides the financial section without TRANSACTIONS read and the customer / bodyguard "View" links without USERS read. `UserDetailsScreen.showAsSidebar` refuses without USERS read, wherever it is called from.

## Emails

`manage-subadmin` emails the sub-admin (best effort; the response has `email_sent`, and the panel warns when it is `false`):

- create: sign-in email, the password the super admin set, and a link to the panel (`ADMIN_PANEL_URL`, else `admin_settings.deeplink_base_url`).
- update: when the role changes (new role name) and/or the password changes (new password).
- delete: access removed.

Editing the permissions of a role does not email its sub-admins.

## Adding a resource

1. New migration: `ALTER TYPE permission_resource ADD VALUE …` (own migration) and map its tables in policies.
2. Add it to `PermissionResource` (`apiValue`, label, icon, `actions`).
3. Map its route in `AdminNavigation._routeResources` and gate its buttons.

## Limits

- Platform-notification triggers still target `role = 'ADMIN'` only.
- The dashboard reads tables directly: a sub-admin without READ sees empty stats.
- Admin screen strings are plain English like the neighbouring admin screens, not ARB.
