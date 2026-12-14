# Database security (Supabase Security Advisor)

Migration `20261209000002_security_advisor_fixes.sql`.

## Rules for new functions and buckets

- New functions in `public` are callable through the API by default. Revoke what is not needed: `REVOKE EXECUTE ON FUNCTION ... FROM PUBLIC, anon, authenticated;`. Trigger and scheduled-job functions need no API access.
- A `SECURITY DEFINER` function skips row level security. Check the caller inside it before returning or changing rows.
- Set `SET search_path = public` on every function.
- A public bucket serves files by link without any policy. Add a `SELECT` policy only for people who may **list** or overwrite files.

## Access set by these functions

| Function / rule | Who sees what |
|---|---|
| `get_conflicting_pending_bookings` | The booking's guard, company or an admin. Others get no rows. |
| `bodyguards_available_for_slots` | Same bodyguards the caller can read from the table. |
| `get_busy_periods` | Slot rows of `CONFIRMED` bookings for the given bodyguards (times only, no customer data). Signed-in users. |
| `listing_documents` | The company and admins: all documents. Everyone else: `APPROVED` only. |
| `documents` bucket | List / read through the API: own folder, or admin. |

## Warnings that remain on purpose

- Signed-in users can call the `SECURITY DEFINER` functions that the apps and access rules use. Removing access would break them.
- `is_admin()` is callable by guests because the public services policy uses it.
- `check_registration_conflict` is called before sign-in. A guest can use it to learn whether an email or phone number is registered, and it removes an unconfirmed, incomplete sign-up for that email or phone.
- `assistant_settings` has no policy: it is read only through functions.

## Open

- The `documents` bucket is public, so anyone holding a file link can open it. Closing that needs signed URLs in both apps.
- Leaked password protection is a dashboard setting (Authentication).

## Check

```bash
supabase db advisors --linked --type security
```
