# GuardUp Development Rules

These rules apply to every Flutter codebase in this repository: the mobile app (`guardup/`) and the admin panel (`guardup_admin/`). They describe **how code must be written**, whatever the state-management library.

| | Mobile app (`guardup/`) | Admin panel (`guardup_admin/`) |
|---|---|---|
| State holder | `Bloc` / `Cubit` (`flutter_bloc`) | Riverpod `Notifier` / `AsyncNotifier` controllers and providers |
| Dependency wiring | `get_it` (`features/<f>/di/<f>.di.dart`) | providers (`features/<f>/di/<f>.providers.dart`) |
| Architecture detail | [documentation/app_architecture.md](documentation/app_architecture.md) | the code in `guardup_admin/lib/features/users/` is the reference |

Where this document says **state holder**, read "Bloc / Cubit" in the app and "controller / provider" in the admin.

Companion documents:
- [AGENTS.md](AGENTS.md): workflow, commands and the pre-commit checklist.
- [documentation/ui_toolkit.md](documentation/ui_toolkit.md): every token, extension and shared widget, to look up before writing UI.

---

## 1. Golden rules

1. **Reuse before you write.** Look for an existing shared widget, extension, token, enum, model or repository method before creating one. If something close exists, extend it instead of copying it.
2. **Layers only talk downwards:** UI → state holder → repository → Supabase. A screen never calls a repository, `Supabase.instance` or the service locator directly.
3. **No magic values.** Spacing, radius, sizes, durations, colors, text styles, table names, column names, RPC names and user-facing strings all come from tokens and constants.
4. **One way to do each thing.** Follow the pattern the codebase already uses for the same problem; consistency beats personal preference.
5. **The database is the source of truth.** Models, enums and queries mirror `supabase/migrations/`. Never invent a table, column, enum value or RPC; leave a `// TODO(<topic>): <question>` instead.
6. **Leave it cleaner.** No dead code, commented-out blocks, debug prints, fake data outside fixtures, or unused imports.

---

## 2. Project structure

Feature-first. Each feature is self-contained:

```
lib/
  app/          app shell: providers, router, theme, global listeners
  core/         constants (tokens, DatabaseTables, JsonKeys, DatabaseFunctions), extensions,
                base repository, error handling (ApiException, asyncHandler), logger, services, utils
  shared/       widgets, models and state helpers used by more than one feature
  features/<feature>/
    data/
      enums/          <name>.enum.dart
      models/         <name>.model.dart, <name>_filters.model.dart, <name>_request.model.dart
      repositories/   <name>.repository.dart
      fixtures/       placeholder / prototype data only
    di/               dependency registration for this feature
    bloc/ | presentation/controllers/   state holders
    presentation/
      screens/        <name>.screen.dart
      widgets/        <name>.widget.dart (plus sheets/, tabs/ where a feature has many)
    <feature>.dart    barrel: exports the feature's public API
```

- Code used by one feature lives in that feature. Move it to `shared/` or `core/` only when a second feature needs it.
- A feature imports another feature through its barrel (`/features/company/company.dart`), not through deep paths into its internals.
- Generated files (`*.g.dart`, `*.freezed.dart`, `lib/gen/`) are never edited by hand.

---

## 3. Layers and data flow

```
Screen / Widget  ──events / method calls──▶  State holder  ──▶  Repository  ──▶  Supabase
      ▲                                           │
      └──────────── state (ApiState / AsyncValue) ┘
```

### 3.1 UI (screens and widgets)
- Renders state and forwards user intent. It does **not** fetch, transform or persist data.
- Never import `supabase_flutter`, never call a repository, never call `sl<…>()` / `GetIt` (except inside a `BlocProvider(create: …)` in the app).
- Side effects (snackbar, navigation, closing a sheet) run in a listener (`BlocListener` / `ref.listen`), never inside `build`.

### 3.2 State holder
- Owns everything loaded from the server, plus loading / success / failure status.
- Receives repositories through its constructor or provider; never reads globals.
- Wraps every repository call in `asyncHandler`, which converts any backend error into an `ApiException`.
- Holds async status in typed state (`ApiState<T>` in the app, `AsyncValue<T>` in the admin), never in loose `bool isLoading` / `String? error` fields.
- Paginated lists use the shared pagination base (`PaginatedBloc` in the app, the admin's `shared/controllers/pagination.controller.dart` + `AdminTableBuilder`); don't hand-roll paging.

### 3.3 Repository
- One repository per table or aggregate: `final class XRepository extends BaseSupabaseRepository<XModel>`.
- Takes the `SupabaseClient` in its constructor (no optional default, no `Supabase.instance`).
- Uses `DatabaseTables`, `JsonKeys` and `DatabaseFunctions` for every table, column and RPC name. Select strings with embeds are `static const` fields. Embeds with more than one foreign-key path use an FK hint (`companies!bodyguards_company_id_fkey`).
- Takes filter objects (`XFilters`) for reads and request objects (`XRequest`) for writes, and returns typed models, never raw maps.
- Throws errors and never swallows them. The state holder decides what the user sees.
- Never reads "the current user" from a global; the caller passes the id.

---

## 4. Models and enums

### 4.1 Models
- `@freezed` + `json_serializable`, mirroring the table field for field (same names, nullability and types as the migration).
- `build.yaml` sets `field_rename: snake`, so add `@JsonKey(name: …)` **only** when the JSON name differs from the snake_case field name (embedded aliases such as `user_services`).
- Embedded relations parse through the shared embedded-parser helpers with `@JsonKey(fromJson: …)`.
- **No getters for display or formatting** (`displayName`, `formattedPrice`, `statusLabel`, …) and no "compatibility" getters. Put them in an extension in `core/extensions/<model>.extension.dart`:

```dart
// ❌ in the model
String get displayName => name.isNotEmpty ? name : 'Unknown';

// ✅ core/extensions/company.extension.dart
extension CompanyModelX on CompanyModel {
  String get displayName => name.isNotEmpty ? name : '—';
}
```

- Filters and requests are separate classes (`BodyguardFilters`, `BankAccountRequest`) with a `toJson()` / `apply()` built from `JsonKeys`. They trim strings and drop nulls; screens never build payload maps.
- Placeholder data lives only in `data/fixtures/<feature>.fixtures.dart`, never as `static fakeData` on a model.

### 4.2 Enums
Every database enum follows one shape:

```dart
enum UserStatus {
  @JsonValue('ACTIVE')
  active('ACTIVE'),
  @JsonValue('PENDING_APPROVAL')
  pendingApproval('PENDING_APPROVAL');

  const UserStatus(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
        UserStatus.active => l10n.statusActive,
        UserStatus.pendingApproval => l10n.statusPendingApproval,
      };

  bool get isActive => this == UserStatus.active;
}
```

- Parse with the shared converter (`SafeEnumConverter` / `values.fromValue(...)`) and **always state the default explicitly**. Pick a safe default: an unknown status must never grant access (`UserStatus` defaults to `incomplete`, never `active`).
- No hand-written `fromApiValue` / `tryFromApiValue` per enum.
- **Persist `apiValue`, never a label.** Labels, colors and icons are for display only.
- Simple `isX` getters on enums are fine; display formatting beyond `label` / `color` / `icon` goes in an extension.

---

## 5. UI rules

### 5.1 Screen shape
Every screen looks the same:

```dart
class GuardProfileScreen extends StatelessWidget {
  static const route = '/bodyguard-profile';

  const GuardProfileScreen({super.key, this.args});
  final GuardProfileArgs? args;

  @override
  Widget build(BuildContext context) => BlocProvider(            // app; the admin uses providers
        create: (_) => sl<GuardProfileBloc>(param1: args?.owner)
          ..add(const GuardProfileStarted()),
        child: const _GuardProfileView(),
      );
}

class _GuardProfileView extends StatefulWidget { … } // only if it owns controllers
```

- The public screen class provides its state holder; a private `_XView` builds the UI.
- `StatefulWidget` only to own controllers (`TextEditingController`, `FormKey`, `ScrollController`, `TabController`, `PaginationController`, `SelectionController`) and dispose them.
- Split big `build` methods into **private widget classes** (`_Header`, `_StatsRow`), not `_buildX()` helper methods, once a section has its own state or is reused. Small static fragments may stay as private methods.
- Every screen handles **loading, empty, error and content** with the shared state views (`AppStateView.loading / empty / error / noResults`, skeletons). There are no blank screens and no raw `CircularProgressIndicator` in the middle of a page.

### 5.2 Local UI state: `ValueNotifier` over `setState`
Use `ValueNotifier<T>` + `ValueListenableBuilder<T>` (or `SelectionController<T>`) for pure UI state (pressed, expanded, selected tab, password visibility). It rebuilds only the part that changes.

```dart
final _obscure = ValueNotifier<bool>(true);

ValueListenableBuilder<bool>(
  valueListenable: _obscure,
  builder: (context, obscure, _) => AppTextField(obscureText: obscure, …),
);
```

- `setState` only when the whole widget genuinely has to rebuild and there is no smaller scope.
- **Server data never lives in a `ValueNotifier` or `setState`.** It lives in the state holder.
- Dispose every notifier and controller you create.

### 5.3 Layout boxes: `QuickContainer`
Use `QuickContainer` (package `quick_container`) for decorated boxes instead of `Container` + `BoxDecoration` + `Padding` + `GestureDetector` stacks:

```dart
QuickContainer(
  p: AppSpacing.md,                         // padding (px / py / pt / pb / pl / pr)
  m: AppSpacing.sm,                         // margin  (mx / my / …)
  color: context.colors.surfaceContainer,
  borderRadius: AppRadius.lg.toBorderRadius,
  borderColor: context.colors.outlineVariant,
  borderWidth: 1,
  onTap: onPressed,                         // with ripple, disabled, loading, animated, shape: .circle
  child: …,
);
```

Use plain `Container` / `DecoratedBox` only when `QuickContainer` cannot express it.

### 5.4 Design tokens and spacing extensions
Never write raw numbers for spacing, radius, sizes or durations.

| Need | Use | Not |
|---|---|---|
| Vertical / horizontal gap | `AppSpacing.md.h`, `AppSpacing.sm.w` | `SizedBox(height: 12)` |
| Padding | `AppSpacing.lg.allPadding`, `.xPadding`, `.yPadding`, `.tPadding`, `.bPadding`, `.lPadding`, `.rPadding` | `EdgeInsets.all(16)` |
| Screen padding | `context.horizontalEdgeInsets`, `context.screenPadding` | hard-coded page insets |
| Radius | `AppRadius.lg`, `AppRadius.md.toBorderRadius`, `.toRadius` | `BorderRadius.circular(16)` |
| Icon / button / input / avatar sizes | `AppSizes.iconMd`, `AppSizes.buttonMd`, `AppSizes.avatarSm` | `size: 20` |
| Animation timing | `AppDurations.fast`, `.normal`, `.medium` | `Duration(milliseconds: 250)` |
| Responsive size | `40.wPercent(context)`, `context.screenWidth`, `.centeredContent(context)` | `MediaQuery.of(context).size.width * 0.4` |

If a value is missing from the scale, add a token, don't inline the number.

### 5.5 Colors and typography
- Colors: `context.colors.<role>` (`primary`, `onSurface`, `surfaceContainer`, `outlineVariant`, `error`, `primaryGradient`, …). Never use `Color(0xFF…)`, `Colors.<name>` (except `transparent`) or `Theme.of(context).colorScheme` in feature code.
- Text: `context.textTheme.<style>` plus the style extensions `.bold()`, `.semiBold()`, `.medium()`, `.colour(c)`, `.size(s)`, `.increaseSize(n)`, `.decreaseSize(n)`, `.lineHeight(h)`. Never build a `TextStyle(...)` from scratch.

```dart
Text(
  context.l10n.sectionTitle,
  style: context.textTheme.titleMedium?.semiBold().colour(context.colors.onSurface),
)
```

### 5.6 Shared widgets first
Before writing a widget, check `shared/widgets/` and [ui_toolkit.md](documentation/ui_toolkit.md). The common ones:

| Need | Use |
|---|---|
| Button | `AppButton` (types, sizes, loading, leading / trailing) |
| Text input / label / dropdown | `AppTextField`, `AppFieldLabel`, `AppDropdown` |
| Rich / expandable text | `AppRichText` + `AppTextSpan` (never raw `RichText`), `AppExpandableText`, `AppShowMoreText` |
| Image / avatar / SVG | `AppImage`, `Assets.svg.<name>.svg(...)`, `Assets.images.<name>` |
| App bar / tabs | `AppAppBar`, `AppTabBar` |
| Card shell | `WrapperCard` |
| Snackbar / toast | `AppSnackbar.success / error / info / warning` |
| Confirm / alert dialog | `AppPopup.show…`, `AppDialogs` |
| Bottom sheet | `AppSheet`, `AppMediaPickerSheet`, `AppAddressPickerSheet` |
| File preview / upload | `AppFilePreviewSheet`, `DocumentUploadCard` |
| Selection | `SelectionController`, `AppSelectableCard`, `AppSelectableChip`, `AppRemovableChip` |
| Lists with paging | `AppPagination` + `PaginationController` |
| Loading / empty / error | `AppStateView.*`, skeletons |

- A widget used by two features moves to `shared/widgets/<group>/`. A one-off widget stays in its feature's `presentation/widgets/`.
- Prefer Flutter built-ins (`ListView.separated`, `Wrap`, `AnimatedSwitcher`, `Visibility`) over custom re-implementations.
- Constructor parameters must cover real variation. Don't add a new widget when a parameter on an existing one would do.

### 5.7 Consistency between screens
- Same structure for similar screens: app bar → content (scrollable) → bottom action bar.
- Same spacing rhythm: section gaps `AppSpacing.xl` / `xxl`, item gaps `AppSpacing.md`, page padding from the context extension.
- Same feedback: success and failure as snackbars from a listener; destructive actions confirmed with `AppPopup`.
- Same list behaviour: pull to refresh, infinite scroll, skeleton on first load, `AppStateView` for empty and error.
- Forms validate on submit with the shared validators (`core/utils/validators.dart`) and disable the submit button while submitting.

---

## 6. Extensions

Extensions in `core/extensions/` are the place for reusable helpers. Use them instead of inline logic:

| File | Use for |
|---|---|
| `context.extension.dart` | `context.colors`, `context.textTheme`, `context.width / height` |
| `spacing.extension.dart` | `.h`, `.w`, `.allPadding`, `.xPadding`, `.yPadding`, `.wPercent()`, `context.screenPadding` |
| `layout.extension.dart` | `context.screenWidth`, `context.maxContentWidth`, `.centeredContent()` |
| `textstyle.extension.dart` | `.bold()`, `.semiBold()`, `.colour()`, `.size()` |
| `number.extension.dart` | `.toInrAmount`, `.toPercentageText`, `.toBorderRadius`, `.toRadius` |
| `string.extension.dart` | `.isEmail`, `.isBlank`, `.getInitials()`, `.titleCase()`, `.masked()`, `.limit()` |
| `datetime.extension.dart` | date formatting and comparisons |
| `localization.extension.dart` | `context.l10n` |
| `api_error.extension.dart` | `context.apiErrorText(error, fallback: …)` |
| `<model>.extension.dart` | display helpers for one model |

- A helper needed twice becomes an extension. Name it after what it extends (`company.extension.dart` → `extension CompanyModelX on CompanyModel`).
- Extensions stay pure: no network calls and no service locator.

---

## 7. Localisation and errors

- **Every user-facing string** goes in `lib/l10n/app_en.arb` (and every other `app_<locale>.arb` that exists) and is read with `context.l10n.<key>`. Keys are descriptive camelCase (`noBodyguardsFound`, not `text12`). Strings with values use ARB placeholders, not concatenation.
- Run `flutter gen-l10n` after editing ARB files.
- Show errors with `context.apiErrorText(error, fallback: context.l10n.…)`. It localises network / timeout / unknown errors and passes specific server messages through.
- Never show `e.toString()`. Never write an empty `catch (_) {}`. If a failure is genuinely harmless, catch the specific type or log it with `AppLogger.w(…)` and say why it is harmless.
- Log with `AppLogger` (`d`, `i`, `w`, `e`) and a `tag`. Never use `print` / `debugPrint`.

---

## 8. Navigation

- Each screen owns its route constant (`static const route = '/guard-detail'`) and registers it in the router. Never hard-code path strings at call sites.
- Route arguments are typed: a model, or a small immutable args class with a `const` constructor declared next to the screen (`GuardDetailsArgs`, `PaymentSuccessArgs`). Never pass a `Map` or a callback through `extra`.
- To continue somewhere after a screen, pass the next route in its args, or return a result with `context.pop(result)`.
- Detail screens accept an **id** plus an optional preview model and load by id when the model is missing (deep links, restored state).
- Dart record typedefs are fine for small local structures where every field is always provided. Route args that callers fill partially must be classes.

---

## 9. Naming

| Kind | File | Class / symbol |
|---|---|---|
| Screen | `guard_detail.screen.dart` | `GuardDetailScreen` with `static const route` |
| Widget | `company_card.widget.dart` (or `_card.dart`, `_sheet.dart`, `_tab.dart` inside `widgets/`) | `CompanyCard` |
| Model | `company.model.dart` | `CompanyModel` |
| Filters / request | `bodyguard_filters.model.dart`, `bank_account_request.model.dart` | `BodyguardFilters`, `BankAccountRequest` |
| Enum | `user_status.enum.dart` | `UserStatus` with `apiValue` |
| Repository | `company.repository.dart` | `CompanyRepository` |
| Extension | `company.extension.dart` | `CompanyModelX` (`<Type>X`) |
| Bloc (app) | `companies_bloc.dart`, `_event.dart`, `_state.dart` | `CompaniesBloc`, `CompaniesStarted`, `CompaniesState` |
| Controller (admin) | `users.controller.dart`, `users.providers.dart` | `UsersController`, `usersControllerProvider` |
| Folders | `enums/`, `models/`, `repositories/`, `screens/`, `widgets/` | always plural |

- Booleans read as questions: `isActive`, `hasDocuments`, `canSubmit`.
- Events and methods describe intent: `PasswordChanged`, `SubmitRequested`, `loadNextPage()`. Avoid `handle`, `doStuff`, `data2`.
- Use the domain's words consistently: one concept, one name, across the database, model, UI and l10n keys.

---

## 10. Code quality

- `final` by default and `const` constructors wherever possible. Immutable state; update it with `copyWith`.
- Small functions with one job. Early returns over nested `if`s.
- Comments explain **why**, not what. Public classes and non-obvious methods get a `///` doc comment.
- No dead code, no commented-out code, no `TODO` without a topic and a question.
- No unused parameters, imports or packages. Remove a package with its native configuration.
- Fake or placeholder data only in `data/fixtures/`. Prototype features without a backend say so at the top of their barrel.
- Formatting: `dart format`. Lints: `flutter analyze` must report **no issues**.
- Tests: every state holder has a test file (bloc_test / mocktail in the app). Models and requests have `toJson` / `fromJson` tests.

---

## 11. Backend and documentation

- Schema changes are migrations in `supabase/migrations/`. Never edit an applied migration; add a new one.
- After a schema change, update the matching models, enums, `DatabaseTables`, `JsonKeys` and `DatabaseFunctions` in **both** apps where they use the table.
- Every backend-facing change ships with its doc in `documentation/` and a link from `README.md`.

---

## 12. Definition of done

A change is done when:
- [ ] It follows the layer rules: no Supabase, repository or service-locator call in UI code.
- [ ] No magic numbers, colors, text styles, strings, table / column / RPC names.
- [ ] It reuses existing widgets, extensions and tokens, with no near-duplicate.
- [ ] Models mirror the database, enums follow §4.2, and models have no display getters.
- [ ] Loading, empty and error states are handled.
- [ ] New strings are in the ARB files.
- [ ] `dart run build_runner build --delete-conflicting-outputs`, `dart format`, `flutter analyze` (no issues) and `flutter test` all pass.
- [ ] Docs are updated if behaviour or schema changed.
