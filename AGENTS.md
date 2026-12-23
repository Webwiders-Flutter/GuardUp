# Working in the GuardUp repository

Read this first, before any change. It tells you what to read, where things are, how to work and how to check your work.

## 1. What is here

| Path | What |
|---|---|
| `guardup/` | Flutter mobile app (customers, bodyguards, companies). `flutter_bloc` + `get_it`. |
| `guardup_admin/` | Flutter admin panel (web first). Riverpod. |
| `supabase/migrations/` | Database schema, RLS, triggers and RPCs: **the source of truth** for models and queries. |
| `documentation/` | Feature and backend docs. `README.md` links each one. |
| `rules.md` | Coding rules for both apps. `guardup/rules.md` is an identical copy. |

## 2. Read before you code

1. [rules.md](rules.md): how code must be written (layers, UI, models, naming).
2. [documentation/ui_toolkit.md](documentation/ui_toolkit.md): the tokens, extensions and shared widgets you must reuse.
3. For the mobile app: [documentation/app_architecture.md](documentation/app_architecture.md) (Bloc, DI, routing, adding a feature).
4. The feature doc in `documentation/` for the area you touch (e.g. `user_profiles.md`, `services.md`, `notifications_and_user_lifecycle.md`).
5. The closest existing feature that already does what you need. Copy its shape.

## 3. Workflow

1. **Understand the data.** Find the table, columns, enums and RPCs in `supabase/migrations/`. Never invent them; if something is missing, ask or leave `// TODO(<topic>): <question>`.
2. **Find what exists.** Search before writing:
   ```bash
   grep -rn "class .*Repository" <app>/lib/features            # repositories
   grep -rln "extension .* on <Type>" <app>/lib/core/extensions # helpers for a type
   ls <app>/lib/shared/widgets/*                                 # shared widgets
   grep -n "<word>" <app>/lib/l10n/app_en.arb                   # existing strings
   ```
3. **Build bottom-up:** model / enum → repository → state holder (+ test) → DI → UI → strings → docs.
4. **Keep the change focused.** Don't reformat or rename unrelated code; don't mix unrelated fixes into one commit.
5. **Run the gate** (§5) and fix everything it reports.
6. **Self-review** against the checklist (§6) before you say you are done. Report what you could not verify (device runs, iOS builds, manual flows).

## 4. Where things go

| You are adding | Put it in |
|---|---|
| Table / column / RPC name | `core/constants/api/database_tables.dart`, `json_keys.dart`, `database_functions.dart` |
| Model, enum, filters, request | `features/<f>/data/models/`, `data/enums/` |
| Query or write | a method on `features/<f>/data/repositories/<name>.repository.dart` |
| Business logic / server state | the feature's Bloc / Cubit (app) or controller / provider (admin) |
| Dependency wiring | `features/<f>/di/` |
| Display helper for a model | `core/extensions/<model>.extension.dart` |
| Reusable widget (2+ features) | `shared/widgets/<group>/` |
| One-feature widget | `features/<f>/presentation/widgets/` |
| User-facing string | `lib/l10n/app_en.arb`, then `flutter gen-l10n` |
| Placeholder / prototype data | `features/<f>/data/fixtures/<f>.fixtures.dart` |
| New spacing / radius / size value | `core/constants/app_spacing.dart`, `app_radius.dart`, `app_sizes.dart` |
| Schema change | a new file in `supabase/migrations/` + doc in `documentation/` + README link |

## 5. Commands (the gate)

Run from the app folder you changed (`guardup/` or `guardup_admin/`):

```bash
dart run build_runner build --delete-conflicting-outputs   # after touching freezed / json models
flutter gen-l10n                                           # after touching .arb files
dart format <the files you touched>                        # not the whole tree
flutter analyze                                            # must print: No issues found!
flutter test
```

- Flavors: `dev`, `staging`, `prod` (`lib/main_<flavor>.dart`). Builds need `--flavor <name>`, e.g. `flutter build apk --debug --flavor dev`.
- Admin scaffolding: `mason make feature` in `guardup_admin/` generates a feature skeleton (`bricks/feature`).

Mobile app audits; each must print nothing:

```bash
cd guardup/lib
grep -rn "Supabase.instance" --include='*.dart' . | grep -v "^./core/di/\|^./bootstrap/"
grep -rn "sl<\|sl\.isRegistered" --include='*.dart' features/*/presentation shared app | grep -v "create:"
grep -rnE "\.(eq|neq|select|order|inFilter|isFilter)\(['\"]" --include='*.dart' --exclude='*.g.dart' .
grep -rln "fakeData\|[Mm]ock" --include='*.dart' --exclude-dir=gen . | grep -v "/fixtures/"
grep -rn "catch (_) {}" --include='*.dart' .
```

(The `sl<` audit can list `create: (_) =>` callbacks split over two lines and the app-level providers in `app/app.dart`; those are allowed.)

## 6. Self-review checklist

- [ ] UI does not call Supabase, a repository or the service locator (except in `BlocProvider(create:)`).
- [ ] Every repository call in a state holder goes through `asyncHandler`; failures carry the `ApiException`.
- [ ] Spacing, radius, sizes and durations use tokens + extensions (`AppSpacing.md.h`, `.allPadding`, `AppRadius.lg`). No raw numbers.
- [ ] Colors from `context.colors`, text from `context.textTheme` + style extensions.
- [ ] Decorated boxes use `QuickContainer`; local UI state uses `ValueNotifier`, not `setState`.
- [ ] Shared widgets are reused (`AppButton`, `AppTextField`, `AppImage`, `AppSnackbar`, `AppPopup`, `AppStateView`, …); no near-duplicate widget was created.
- [ ] Loading, empty and error states are handled.
- [ ] Strings are in `app_en.arb`; errors are shown via `context.apiErrorText`.
- [ ] Models mirror the migration and have no display getters; enums use `apiValue` and parse with an explicit default.
- [ ] Table, column and RPC names come from `DatabaseTables` / `JsonKeys` / `DatabaseFunctions`.
- [ ] Route arguments are typed (model or args class), never a `Map` or callback.
- [ ] File and class names follow `rules.md` §9.
- [ ] New state holder has a test; gate is green.
- [ ] Docs updated for behaviour or schema changes.

## 7. Things that are easy to get wrong

- **Unknown enum values must be safe.** `UserStatus` defaults to `incomplete`, never `active` (an unknown status must not grant access).
- **Customers cannot read `public.users`.** Listing queries use the computed fields (`account_status`, `listing_services`, `listing_availabilities`); an `!inner` join to `users` silently empties the list. See `documentation/user_profiles.md`.
- **Persist `apiValue`, not labels.** Labels are translated; the database is not.
- **Do not show `e.toString()`.** `ApiException.toString()` is a multi-line debug dump.
- **Money totals count `completed` transactions only.** Pending, failed, refunded and rejected ones are never summed (dashboard, earnings, wallet balance).
- **`rules.md` exists twice** (root and `guardup/`). Keep both copies identical.
