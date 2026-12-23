# GuardUp Mobile App — Architecture

How `guardup/` (the Flutter mobile app) is put together, and the rules for adding to it. The patterns mirror the admin panel (`guardup_admin/`), translated from Riverpod to `flutter_bloc` + `get_it`.

How we got here: [app_bloc_migration_plan.md](app_bloc_migration_plan.md). General coding rules: [`rules.md`](../rules.md). Tokens, extensions and shared widgets: [ui_toolkit.md](ui_toolkit.md). Agent workflow: [`AGENTS.md`](../AGENTS.md).

---

## 1. Layers

```
presentation (screens, widgets)
      │  BlocProvider / context.read / BlocBuilder / BlocListener
      ▼
bloc (Bloc / Cubit, state = ApiState fields)
      │  constructor-injected repositories
      ▼
data (repositories → Supabase; models, enums, request / filter objects)
```

- **Widgets never talk to Supabase or `get_it`.** The only `sl<…>()` in presentation is inside `BlocProvider(create: …)` and the app-wide providers in `app/app.dart`.
- **Blocs never import Flutter widgets** and never read globals. Everything they need comes in through the constructor (repositories, `AuthRepository` for the signed-in user id, closures such as `onLanguageChanged`).
- **Repositories** are the only code that touches `SupabaseClient`. They throw; they never swallow errors.

## 2. Folder layout

```
lib/
  app/            app.dart (providers), routes/ (router, redirect), session/, gate/, screens/ (shell, not found, update)
  bootstrap/      startup
  core/           constants (DatabaseTables, JsonKeys, DatabaseFunctions), di/, error/, extensions/,
                  repositories/base.repository.dart, services/, state/api_state.dart, utils/
  features/<f>/
    bloc/         one folder per bloc: <name>_bloc.dart, _event.dart, _state.dart (or a single cubit file)
    data/
      enums/      <name>.enum.dart
      models/     <name>.model.dart (freezed), filters and request models
      repositories/<name>.repository.dart
      fixtures/   placeholder / prototype data only
    di/<f>.di.dart
    presentation/ screens/<name>.screen.dart, widgets/<name>.widget.dart, sheets, tabs
    <f>.dart      barrel
  shared/         cross-feature widgets, models (RecordOwner), PaginatedBloc
  gen/            generated (l10n, assets)
```

Every feature reads real data. `data/fixtures/` only holds the sample rows drawn behind loading skeletons, and the fallback legal text.

## 3. State: Bloc vs Cubit

Use **Bloc** for anything with user intents, multiple async steps, forms, pagination, optimistic updates or realtime streams.

Use **Cubit** only when all of these hold: a single value or tiny state, at most two trivial methods, no form, no pagination. The allowed Cubits are:

| Cubit | Why |
|---|---|
| `LanguageCubit` | one value, persisted |
| `ConnectivityCubit` | one value from a stream |
| `UnreadNotificationCountCubit` | one `int` |
| `UserDeviceCubit` | fire-and-forget device sync |
| `AdminSettingsCubit` | one settings value + realtime |
| `AppGateCubit` | derived from settings |
| `ServicesCatalogCubit` | cached read-only list |
| `UnreadMessageCountCubit` | one `int` |
| `WalletBalanceCubit` | one value |

Some later features also use a Cubit: booking (`BookingActionCubit`, `BookingDetailsCubit`, `BookingPeriodCubit`, `BookingTrackingCubit`, `SharedLocationCubit`, `LocationShareLinkCubit`, `LocationSharingResumeCubit`), chat (`ChatCubit`), blocking and reports (`BlockedUsersCubit`, `UserBlockCubit`, `ReportUserCubit`), location (`CurrentPlaceCubit`, `DeviceLocationCubit`), ads (`BookedAdDatesCubit`) and withdrawals (`WithdrawalRequestCubit`). Leave them as they are; use a Bloc for new work that does not meet the rule above.

### Bloc conventions

- **One immutable state class** (`extends Equatable`, `copyWith`). Async parts are `ApiState<T>` fields (`loadStatus`, `submitStatus`, `actionStatus`), not a state subclass per status.
- **Every repository call goes through `asyncHandler`**, which turns Postgrest / Storage / Auth / socket errors into an `ApiException`:

  ```dart
  try {
    final data = await asyncHandler(() => _repository.getFor(owner));
    emit(state.copyWith(loadStatus: ApiState.success(data)));
  } on ApiException catch (e) {
    emit(state.copyWith(loadStatus: ApiState.failure(e.message, error: e)));
  }
  ```

  Never `e.toString()`: `ApiException.toString()` is a multi-line debug dump.
- **Concurrency** (`bloc_concurrency`): `restartable()` for loads and filter changes, `droppable()` for "load more" and submits.
- **One-shot effects** (snackbar, navigation, closing a sheet) are an `ApiState` status field that goes `initial → loading → success | failure` on every attempt. React with `BlocListener(listenWhen: (p, c) => p.submitStatus != c.submitStatus)`. Because each attempt passes through `loading`, a repeated identical failure still fires.
- **Lists use `PaginatedBloc<T, F>`** (`shared/bloc/pagination/`). Subclasses implement `fetchPage`; the base class handles first page, search, next page, stale responses and the last page. Events: `PaginationLoadRequested`, `PaginationSearchChanged`, `PaginationNextPageRequested`. Wire it to `AppPagination` with a `PaginationController` (`onRefresh` → load, `onLoadMore` → next page).

## 4. Dependency injection

- `core/di/injection_container.dart` registers `SupabaseClient`, `GoTrueClient`, `LocalStorage`, `FileStorageService`, `AddressSearchService` and the connectivity / language cubits, then calls each feature's `register<Feature>Dependencies(sl)` in dependency order. **DI only registers; it never subscribes to streams or loads data.**
- **Repositories and services:** `registerLazySingleton`, with the client passed to the constructor (`ServicesRepository(sl<SupabaseClient>())`).
- **App-wide blocs and cubits** (`AuthBloc` and the Cubit allow-list): lazy singletons, provided once in `app/app.dart` with `BlocProvider.value`.
- **Screen blocs:** `registerFactory` (or `registerFactoryParam` for runtime arguments), created where they are used:

  ```dart
  BlocProvider(
    create: (_) => sl<GuardProfileBloc>(param1: owner, param2: bodyguard)
      ..add(const GuardProfileStarted()),
    child: const _GuardProfileView(),
  )
  ```

- **Session side effects** live in `app/session/session_listener.dart`, a `BlocListener<AuthBloc, AuthState>` in `App.builder`. When the user or session status changes, it loads or clears the unread notification count and registers or removes this device's push token. FCM token refreshes are handled inside `UserDeviceCubit`, which receives a `currentUserId` closure.

## 5. Widgets

- A screen is a `StatelessWidget` that provides its bloc, plus a private `_XView` that is a `StatefulWidget` **only** when it owns controllers (`TextEditingController`, `FormKey`, `ScrollController`, `PaginationController`, `TabController`).
- Data loaded from the server lives in bloc state, never in a `ValueNotifier` or `setState`. `ValueNotifier` is fine for pure UI state (pressed, expanded, local selection), per `rules.md` §5.2.
- Read state with `context.select` / `BlocSelector` for small parts and `BlocBuilder(buildWhen:)` for sections. Side effects go only in `BlocListener`.
- Pre-fill text controllers from loaded data once, in a `BlocListener` with `listenWhen: (p, c) => p.loadStatus.isLoading && c.loadStatus.isSuccess`.
- Session data comes from `context.read<AuthBloc>()` / `context.select((AuthBloc b) => b.state.user?.name)`.

## 6. Models, enums and requests

- Models are `@freezed` + `json_serializable`, mirroring the admin model of the same table field for field. `build.yaml` sets `field_rename: snake`, so add `@JsonKey(name:)` only for aliases (e.g. `user_services`).
- **No display getters on models.** Formatting goes in `core/extensions/` (`bodyguard.extension.dart`, `company.extension.dart`, …).
- Enums follow the admin pattern: `@JsonValue('X')`, `final String apiValue`, `label(l10n)`, optional `color` / `icon`. Parse with `SafeEnumConverter` / `values.fromValue(...)`, always with an explicit default. The default for `UserStatus` is `incomplete`, never `active`. Persist `apiValue`, never labels.
- Writes go through request models (`UserAccountRequest`, `BodyguardProfileRequest`, `BankAccountRequest`, …) whose `toJson()` uses `JsonKeys`. Reads with criteria go through filter objects (`BodyguardFilters`, `CompanyFilters`, …).
- **No raw strings in queries or payloads.** Use `DatabaseTables`, `JsonKeys` and `DatabaseFunctions`, and keep select strings as `static const` in the repository. Embeds with more than one FK path use an FK hint (`company:companies!bodyguards_company_id_fkey(...)` in `BodyguardRepository`).

## 7. Errors and localisation

- `asyncHandler` builds generic messages (network, timeout, unknown) in English because it has no `BuildContext`. Show any error through `context.apiErrorText(error, fallback: …)` (`core/extensions/api_error.extension.dart`), which localises those generic types and passes specific server messages through.
- Every user-facing string lives in `lib/l10n/app_en.arb` and is read with `context.l10n.<key>`. Run `flutter gen-l10n` after editing the arb. The app currently ships English only; an `app_ar.arb` would add Arabic. Placeholder data in fixtures is not localised.
- No empty `catch (_) {}`. A best-effort step that may fail logs with `AppLogger.w` and says why the failure is harmless.

## 8. Routing

- Each screen owns its path (`static const route = '/guard-detail'`), registered in `app/routes/app_router.dart`.
- Route arguments are typed. Pass a model (`BodyGuardModel`, `CompanyModel`, …) or a small `const` args class declared next to its screen (`GuardDetailsArgs`, `EmailVerificationArgs`, `PaymentSuccessArgs`, `SearchBodyguardsArgs`, …). **Never** pass a `Map` or a callback through `extra`. To continue somewhere after a screen, name the next route (`PaymentSuccessArgs.nextRoute`) or return a result with `context.pop(result)`.
- Detail screens take an id plus an optional preview model, and their bloc loads by id when the model is missing (deep links, process death).
- The redirect logic is the pure function `resolveRedirect` in `app/routes/redirect.dart`, covered by `test/app/redirect_test.dart`.

## 9. Adding a feature (example: `services`)

1. **Model:** `features/services/data/models/service.model.dart`, freezed, mirroring the table (`id, name, description, iconName, iconUrl, isActive, displayOrder, createdAt, updatedAt`). Run `dart run build_runner build --delete-conflicting-outputs`.
2. **Repository:** `ServicesRepository extends BaseSupabaseRepository<ServiceModel>`, taking the `SupabaseClient` and using `DatabaseTables.services` and `JsonKeys`. Add query methods (`getActive`, `getAssignedIds`) and RPC calls via `DatabaseFunctions` (`assign` → `set_user_services` / `set_bodyguard_services`).
3. **State:** pick by §3. The read-only catalogue is the allow-listed `ServicesCatalogCubit` (`ApiState<List<ServiceModel>>`, `load({force})`). The searchable picker list is `ServicesBloc extends PaginatedBloc<ServiceModel, bool>`, which only implements `fetchPage`.
4. **DI:** `features/services/di/services.di.dart` registers the repository (lazy singleton), the catalogue cubit (lazy singleton, provided in `App` with `..load()`) and `ServicesBloc` (factory). Call `registerServicesDependencies(sl)` from `injection_container.dart`.
5. **Barrel:** export models, repository and blocs from `features/services/services.dart`.
6. **UI:** read the catalogue with `context.read<ServicesCatalogCubit>()`. Create the picker's bloc with `BlocProvider(create: (_) => sl<ServicesBloc>()..add(const PaginationLoadRequested()))`. Add strings to `app_en.arb`.
7. **Tests:** at least one test per bloc (`bloc_test` + `mocktail`, mocking the repository), plus model / request `toJson` / `fromJson` tests.
8. **Docs:** a backend-facing change ships with its page in `documentation/` (here [services.md](services.md)).

## 10. Gate (run before every commit)

```bash
cd guardup
dart run build_runner build --delete-conflicting-outputs
dart format <files you touched>
flutter analyze      # no issues
flutter test
```

The audit commands in §11 of the migration plan must all print nothing.
