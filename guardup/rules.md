# GuardUp Development Rules & Architectural Guidelines

This document outlines the fundamental development principles, architectural patterns, and coding standards for the GuardUp Flutter codebase.

---

## 1. State Management: ValueNotifier over setState
- Prefer `ValueNotifier<T>` with `ValueListenableBuilder<T>` (or specialized controllers like `SelectionController<T>`) over full-widget `setState()`.
- Keeps rebuild scopes minimal, isolated, and performant without triggering unnecessary full-tree widget rebuilds.
- Server data and feature logic live in a `Bloc` (or one of the allow-listed `Cubit`s), never in a `ValueNotifier` / `setState`. Blocs are created with `BlocProvider(create: (_) => sl<XBloc>()..add(const XStarted()))`; widgets otherwise read them with `context.read` / `context.select` / `BlocBuilder` and never call `sl<…>()`.
- Use **Bloc** for user intents, multi-step async work, forms, pagination, optimistic updates and realtime streams. Use **Cubit** only for a single value with at most two trivial methods (allow-list: `LanguageCubit`, `ConnectivityCubit`, `UnreadNotificationCountCubit`, `UserDeviceCubit`, `AdminSettingsCubit`, `AppGateCubit`, `ServicesCatalogCubit`). Lists extend `PaginatedBloc`.
- Async state is `ApiState<T>` fields on one immutable state class; repository calls go through `asyncHandler`; side effects (snackbar, navigation) only in `BlocListener`. Full rules: `documentation/app_architecture.md`.

```dart
// Preferred: Isolated rebuild using ValueNotifier
final ValueNotifier<bool> isPressedNotifier = ValueNotifier<bool>(false);

ValueListenableBuilder<bool>(
  valueListenable: isPressedNotifier,
  builder: (context, isPressed, child) {
    return AnimatedScale(
      scale: isPressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 120),
      child: child,
    );
  },
  child: const MyStaticChild(),
);
```

---

## 2. Utilize Prebuilt & Custom Components
- Always reuse and build upon existing shared components instead of creating ad-hoc duplicate implementations or using raw Flutter primitives:
  - **Typography & Rich Text**: `AppRichText` (with `AppTextSpan`) - **NEVER use raw `RichText`**.
  - **Buttons**: `AppButton` (supports sizes, variants, loading states, custom borders, gradients, and box shadows).
  - **Inputs & Fields**: `AppTextField`, `AppFieldLabel`, `DocumentUploadCard`, `AppMediaPickerSheet`.
  - **Feedback & Overlays**: `AppSnackbar`, `AppSheet`, `AppPopup`, `AppDialog`, `AppFilePreviewSheet`.
  - **Navigation**: `AppAppBar`, `AppTabBar`, `AppTabView`.
  - **Selection**: `SelectionController`, `AppSelectableCard`, `AppSelectableChip`, `PlanSelectionCard`.
  - **Images & Icons**: `AppImage`, `Assets.svg.*.svg(...)`.

---

## 3. Theme, Colors & Typography: Always Use Context Extensions
- Never hardcode raw hex colors or access `Theme.of(context)` directly for colors and text styles.
- Always use the centralized extensions:
  - **Colors**: `context.colors.*` (`context.colors.primary`, `context.colors.surfaceContainer`, `context.colors.outlineVariant`, etc.).
  - **Typography**: `context.textTheme.*` combined with style extensions (`.bold()`, `.semiBold()`, `.medium()`, `.colour(...)`, `.size(...)`, `.decreaseSize(...)`).

```dart
// Preferred
Text(
  'Section Header',
  style: context.textTheme.titleMedium?.bold().colour(context.colors.onSurface),
)
```

---

## 4. Design Tokens & Extension Synergy
- Always use semantic design tokens instead of magic numbers:
  - **Spacing**: `AppSpacing.*` (`xs`, `sm`, `md`, `lg`, `xl`, `xxl`, `huge`, `massive`).
  - **Corner Radius**: `AppRadius.*` (`sm`, `md`, `lg`, `xl`, `xxl`, `round`, `full`).
  - **Durations**: `AppDurations.*` (`fast`, `normal`, `medium`, `slow`).
  - **Sizes**: `AppSizes.*`.
- Combine tokens with spacing extensions for clean, readable layout code:
  - `AppSpacing.md.h` (vertical SizedBox)
  - `AppSpacing.sm.w` (horizontal SizedBox)
  - `AppSpacing.lg.allPadding` (EdgeInsets.all)
  - `context.horizontalEdgeInsets` (standard screen horizontal insets)
  - `AppRadius.md.toBorderRadius`

---

## 5. Responsive Dimensions: MediaQuery Extensions
- For dynamic dimensions relative to screen size, use the `BuildContext` and `num` extensions:
  - `context.height` and `context.width`
  - `context.horizontalScreenPadding`
  - Responsive percentage helpers: `32.wPercent(context)`, `20.hPercent(context)`
  - `context.systemPadding`

---

## 6. Screen Layout Structure & IntrinsicHeight Precautions

### A. Fixed Form & Onboarding Screens (Spacer + IntrinsicHeight)
Use the `LayoutBuilder + ConstrainedBox + IntrinsicHeight + Spacer()` pattern **ONLY** for static forms, authentication, and fixed-item selection screens (e.g. Login, Signup, Forgot Password, Change Password, Upload Documents, Membership Plans):
- It pins the primary bottom button (`AppButton`) to the bottom of the viewport on tall displays.
- It smoothly becomes scrollable without keyboard overflow when the keyboard appears or on smaller viewports.

```dart
@override
Widget build(BuildContext context) {
  return Scaffold(
    
    appBar: AppAppBar.transparent(
      title: 'Screen Title', // or titleWidget
      showBackIcon: true,
      centerTitle: true,
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: context.horizontalEdgeInsets,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSpacing.lg.h,

                    // Static screen content...

                    const Spacer(),
                    AppSpacing.lg.h,

                    // Bottom Primary Action Button
                    AppButton(
                      text: 'Continue',
                      
                      onPressed: _handleContinue,
                    ),
                    AppSpacing.xl.h,
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
```

### ⚠️ CRITICAL PRECAUTION: Do NOT Blindly Use IntrinsicHeight
> **Never wrap dynamic lists, pagination, or shrink-wrapping viewports in `IntrinsicHeight`:**
> 1. **No `ListView(shrinkWrap: true)` inside `IntrinsicHeight`**: Flutter will throw `RenderShrinkWrappingViewport does not support returning intrinsic dimensions`. If you have a small fixed list inside an IntrinsicHeight layout (e.g. 3 membership plans), use a plain `Column` with a `for` loop (`for (final item in items)`) instead of `ListView`.
> 2. **Breaks Lazy Virtualization**: `IntrinsicHeight` performs a speculative layout pass forcing every descendant to be pre-measured. This destroys `ListView.builder` and `AppPagination` lazy-loading, forcing off-screen items into memory all at once.
> 3. **Severe Frame Drops & Layout Errors**: When dynamic or paginated lists grow, calculating the intrinsic height of every component causes heavy CPU spikes, frame stuttering, and unbounded height assertion failures.

### B. Dynamic Lists, Paginated Feeds, & Content Screens
For screens displaying lists, paginated feeds (`AppPagination`), or variable dynamic content:
- **Paginated / Full Lists**: Use a `Column` with `Expanded(child: AppPagination<T>(...))` or `Expanded(child: ListView.separated(...))`.
- **Mixed Content + List**: Use `CustomScrollView` with slivers (`SliverToBoxAdapter` for headers/controls and `SliverList` for lazy-loaded items).
- **Simple Dynamic Forms without Sticky Spacers**: Use a direct `SingleChildScrollView(padding: context.horizontalEdgeInsets, child: Column(...))` without `IntrinsicHeight`.

---

## 7. Professional, Flexible, & Scalable Code Quality
- **Feature-First Architecture**: Group related components, models, blocs, and screens within `lib/features/<feature_name>/` (e.g. `auth`, `legal`, `payments`).
- **Clean Barrels**: Export public models, screens, and widgets in `<feature_name>.dart`.
- **Localization**: Never hardcode user-facing strings; add keys to `lib/l10n/app_en.arb` (and `app_ar.arb` once Arabic ships) and access via `context.l10n.*`. Show errors with `context.apiErrorText(error, fallback: …)`.
- **Layers**: widgets → blocs → repositories. Only repositories touch Supabase; they take the `SupabaseClient` in the constructor, use `DatabaseTables` / `JsonKeys` / `DatabaseFunctions` (no raw strings), and throw instead of swallowing errors. DI (`features/<f>/di/<f>.di.dart`) only registers: repositories are lazy singletons, screen blocs are factories.
- **File names**: `<name>.screen.dart`, `<name>.widget.dart`, `<name>.model.dart`, `<name>.enum.dart`, `<name>.repository.dart`, `<name>.extension.dart`, `<name>_bloc.dart` / `_event.dart` / `_state.dart`, in `data/enums/` and `data/models/`.
- **Screen-Owned Routes**: Every screen declares its own path (`static const route = '/my-wallet';`, or several named constants such as `LegalContentScreen.termsRoute`). Navigate with `context.push(MyWalletScreen.route)` and register the same constant in `app_router.dart`. There is no central `AppRoutes` file; never hardcode path strings.
- **Null-Safety & Immutability**: Prefer `final` and `const` constructors wherever possible.
- **Dumb Presentation vs Business Logic**: Keep presentation widgets modular and composable. Delegate state transitions to controllers (`SelectionController`) or BLoCs.

---

## 8. Structured Arguments: Route Args Classes, Records for Local Helpers
- **Route arguments** (`extra`) are a model or a small immutable class with a `const` constructor, declared next to its screen. Never pass a `Map` or a callback through `extra`; to continue after a screen, pass the next route (e.g. `PaymentSuccessArgs.nextRoute`) or return a result with `context.pop(result)`.
- Callers often pass only some fields, so a class with optional named parameters is safer than a record typedef: a record literal must spell out every named field and a mismatched shape fails the cast at runtime.

```dart
/// Route arguments for [MembershipPlansScreen].
final class MembershipPlanArgs {
  const MembershipPlanArgs({
    this.mode,
    this.bookingAmount,
    this.operativeName,
    this.activePlanId,
  });

  final MembershipPlanMode? mode;
  final double? bookingAmount;
  final String? operativeName;
  final String? activePlanId;
}

// Navigation: pass only what you need.
context.push(
  MembershipPlansScreen.route,
  extra: const MembershipPlanArgs(mode: MembershipPlanMode.profile),
);

// app_router.dart
final args = state.extra as MembershipPlanArgs?;
```

- Dart 3 record typedefs with named fields stay fine for small **local** structures where every field is always provided (e.g. `({String label, double? value})` filter options inside a screen).
