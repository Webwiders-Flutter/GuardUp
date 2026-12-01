# Saved Guards ("My Guards")

Customers tap a heart on a bodyguard to keep them in **My Guards** (Profile → MY GUARDS).

## Database

| Object | Migration | What |
|---|---|---|
| `public.saved` | `20261201000002_create_saved_table.sql` | One row per saved item: `customer_id`, `reference_id`, `reference_type`. Unique on all three. |
| `public.saved_reference_type` | same | `GUARD` (`reference_id` = `bodyguards.id`) or `COMPANY` (`reference_id` = `companies.id`). |
| `is_saved(bodyguards)` | `20261201000016_bodyguard_is_saved_computed_field.sql` | Computed field: `true` when the signed-in user (`auth.uid()`) saved this bodyguard. |

RLS on `saved`: a customer can read, insert, update and delete only their own rows
(`customer_id = auth.uid()`); admins can access every row.

`reference_id` has no foreign key because it can point at either table. PostgREST
therefore cannot embed `saved`, so the app reads the heart through the computed field:

```
bodyguards?select=*,is_saved,…               -> heart on every card / details
bodyguards?…&is_saved=eq.true                -> My Guards
```

`is_saved` is `SECURITY INVOKER` and checks `customer_id = auth.uid()` explicitly, so
an admin's own saves are the only ones that count for an admin. Executing it is revoked
for `anon`.

Rows are not cleaned up when a bodyguard is deleted (no FK). Such rows match no
bodyguard and stay invisible.

## Mobile app

| Layer | Where |
|---|---|
| Enum / model | `features/saved/data/enums/saved_reference_type.enum.dart`, `data/models/saved.model.dart` |
| Writes | `SavedRepository.toggleSave(customerId, referenceId, referenceType, isSaved)` |
| Heart state | `BodyGuardModel.isSaved` (selected in `BodyguardRepository._detailsSelect`) |
| Filter | `BodyguardFilters.savedOnly` → `is_saved=eq.true`; preset `BodyguardFilters.myGuards` |
| Lists | `BodyguardsBloc` + `BodyguardSaveToggled(guard)` |
| Details | `BodyguardDetailsBloc` + `BodyguardDetailsSaveToggled()` |
| UI | `GuardSaveButton` on `BodyGuardCard` (`onSaveToggle`) and `GuardProfileHeaderWidget`; `MyGuardsScreen` (`/my-guards`) |

Behaviour:

- `toggleSave` takes the **target** state, not a flip: save = upsert with
  `ignoreDuplicates`, unsave = delete. Repeating a call does nothing more.
- Blocs flip `isSaved` optimistically, process toggles one after another (`sequential`),
  and revert on failure. The error is in `actionStatus` and is shown by
  `BodyguardsSaveErrorListener` (lists) or the details screen listener.
- After each successful write, `SavedRepository.changes` (a broadcast stream on the
  singleton repository) tells every open `BodyguardsBloc`. The open lists update their
  hearts. With `savedOnly` filters, an unsaved guard leaves the list and a guard saved
  elsewhere reloads it.
- Only customers see the heart: `BodyGuardCard` shows it when the role is customer and
  `onSaveToggle` is set; the details screen also hides it for the company view.
- My Guards uses `[ACTIVE]` guards with no expired documents, solo **and**
  company-managed. A saved guard that stops matching (blocked, documents expired) is
  hidden until it matches again.

Companies (`COMPANY` rows) are supported by the table but not yet by the app. To add
them, create `is_saved(companies)` and use the same pattern in `CompaniesBloc`.
