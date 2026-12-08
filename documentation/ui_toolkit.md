# UI Toolkit

Everything you should reuse when building UI. **Check this page before writing a widget, a style or a helper.** Paths are relative to `guardup/lib/`. The admin panel (`guardup_admin/lib/`) has the same tokens, extensions and most of the same shared widgets, plus admin-only ones listed at the end.

Rules for using them: [rules.md §5–6](../rules.md).

---

## 1. Design tokens (`core/constants/`)

### Spacing: `AppSpacing` (`app_spacing.dart`)

| Token | xxs | xs | ssm | sm | smd | md | mlg | lg | xlg | xl | xxl | round | xxxl | huge | massive | giant | colossal |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| px | 2 | 4 | 6 | 8 | 10 | 12 | 14 | 16 | 18 | 20 | 24 | 28 | 32 | 40 | 48 | 56 | 64 |

Typical rhythm: inside a card `sm`–`md`; between items `md`; between sections `xl`–`xxl`; screen edges come from `context.horizontalEdgeInsets`.

### Radius: `AppRadius` (`app_radius.dart`)

`none 0 · xs 4 · ssm 6 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · round 28 · full 999`

Cards `lg`, inputs and buttons `md`, chips `full`, bottom sheets `xl` (top corners).

### Sizes: `AppSizes` (`app_sizes.dart`)

| Group | Tokens |
|---|---|
| Icons | `iconTiny 10`, `iconXxs 12`, `iconXs 14`, `iconSm 16`, `iconSmd 18`, `iconMd 20`, `iconLg 24`, `iconMdl 28`, `iconXl 32`, `icon2Xl 40`, `iconHuge 48`, `iconGiant 56`, `iconColossal 64` |
| Buttons | `buttonSm 36`, `buttonNormal 44`, `buttonMd 48`, `buttonLg 56` |
| Inputs | `inputSm 38`, `inputMd 48`, `inputLg 56` |
| Avatars | `avatarXs 24`, `avatarSm 32`, `avatarMd 40`, `avatarLg 48`, `avatarSmd 56`, `avatarXl 64`, `avatar2Xl 72`, `avatarColossal 96` |
| Progress | `progressSm 16`, `progressMd 20`, `progressLg 24` |

### Durations: `AppDurations` (`app_durations.dart`)

`fastest 100ms · fast 200ms · normal 250ms · medium 300ms · slow 500ms · slower 800ms · snackbarShort 3s · snackbar 4s`

### Other constants
- `AppRegex` (`app_regx.dart`): shared regular expressions.
- `AppLocalStorageKeys`: keys for local storage.
- `core/constants/api/`: `DatabaseTables`, `JsonKeys`, `DatabaseFunctions`, `StorageBuckets`, `ApiEndpoints`.

---

## 2. Theme

### Colors: `context.colors.<role>`

| Group | Roles |
|---|---|
| Brand | `primary`, `onPrimary`, `primaryContainer`, `onPrimaryContainer`, `secondary`, `onSecondary`, `secondaryContainer` |
| Surfaces | `surface`, `surfaceDim`, `surfaceContainer`, `surfaceContainerHigh` |
| Text on surface | `onSurface`, `onSurfaceVariant`, `onSurfaceMuted`, `onSurfaceTertiary` |
| Lines | `outline`, `outlineVariant`, `borderColor` |
| Status | `success` / `successContainer`, `warning` / `warningContainer`, `info` / `infoContainer`, `error` / `errorContainer` / `onError` |
| Gradients | `primaryGradient`, `surfaceGradient`, `surfaceGradientUnselected` |
| Other | `transparent` |

### Text: `context.textTheme.<style>` + style extensions
Material styles (`displaySmall` … `labelSmall`) customised in `app/theme/app_text_theme.dart`. Adjust them with `core/extensions/textstyle.extension.dart`:

`.bold()` `.semiBold()` `.medium()` `.regular()` `.weight(w)` · `.size(s)` `.increaseSize(n)` `.decreaseSize(n)` · `.colour(c)` · `.lineHeight(h)` · `.textSpacing(ls)` `.increaseLetterSpacing(n)` · `.italic()` `.underline()`

```dart
style: context.textTheme.bodyMedium?.medium().colour(context.colors.onSurfaceVariant)
```

### Assets
Generated in `gen/assets.gen.dart`: `Assets.svg.<name>.svg(width:, height:, colorFilter:)`, `Assets.images.<name>.path`. Never type asset paths as strings.

---

## 3. Extensions (`core/extensions/`)

| File | Members |
|---|---|
| `spacing.extension.dart` (on `num`) | `.h`, `.w` (gap `SizedBox`), `.allPadding`, `.xPadding`, `.yPadding`, `.tPadding`, `.bPadding`, `.lPadding`, `.rPadding`, `.wPercent(context)`, `.hPercent(context)` |
| `spacing.extension.dart` (on `BuildContext`) | `screenPadding`, `horizontalEdgeInsets`, `verticalEdgeInsets`, `horizontalScreenPadding`, `verticalScreenPadding` |
| `layout.extension.dart` | `context.screenWidth`, `screenHeight`, `safeAreaPadding`, `maxContentWidth`; `widget.centeredContent(context)` |
| `context.extension.dart` | `context.colors`, `textTheme`, `width`, `height`, `systemPadding`, `jumpToNavTab(i)` |
| `localization.extension.dart` | `context.l10n` |
| `api_error.extension.dart` | `context.apiErrorText(error, fallback:)` |
| `number.extension.dart` | `.toInrAmount`, `.toUsd`, `.toPercentageText`, `.toPaise`, `.toRupees`, `.toRadius`, `.toBorderRadius` |
| `string.extension.dart` | `.isEmail`, `.isPhone`, `.isUrl`, `.isNumeric`, `.isBlank`, `.isNotBlank`, `.digitsOnly`, `.capitalize()`, `.titleCase()`, `.removeExtraSpaces()`, `.limit(n)`, `.getInitials()`, `.masked()`, `.toE164()`, `.toIntOrNull`, `.toDoubleOrNull`, `.equalsIgnoreCase()`, `.containsIgnoreCase()`; on `String?`: `.isNullOrBlank`, `.isNotNullOrBlank` |
| `datetime.extension.dart` | `.ddMMyyyy`, `.ddMMMMyyyy`, `.yyyyMMdd`, `.monthYear`, `.readableDate`, `.fullReadableDate`, `.shortDate`, `.compactDate`, `.postDate`, `.time12h`, `.time24h`, `.chatTime`, `.fullDateTime`, `.dateWithTime`, `.formattedDateTime` |
| `list.extension.dart` | `.updateItem(id:, item:)`, `.reorderWithSortOrder(...)` |
| `file_object.extension.dart` | file name / size / storage path helpers for `XFile` |
| Model extensions | `bodyguard.extension.dart` (`BodyGuardModelX`), `company.extension.dart` (`CompanyModelX`), `availability.extension.dart`, `service.extension.dart`, `business_type.extension.dart`, `booking.extension.dart` (`BookingChatX`), `conversation.extension.dart` (`ConversationModelX`) |

Validation: `core/utils/validators.dart` → `Validators.required`, `.email`, `.password`, `.strongPassword`, `.name`, `.minLength`, `.maxLength`, … (localised messages).

---

## 4. Boxes: `QuickContainer` (package `quick_container`)

One widget for size, padding, margin, decoration, border and tap handling.

| Group | Parameters |
|---|---|
| Size | `w`, `h`, `minW`, `minH`, `maxW`, `maxH` |
| Padding | `p`, `px`, `py`, `pt`, `pb`, `pl`, `pr` |
| Margin | `m`, `mx`, `my`, `mt`, `mb`, `ml`, `mr` |
| Fill | `color`, `gradient`, `image`, `blendMode` |
| Shape | `shape` (`.circle`, …), `radius`, `radiusTL/TR/BL/BR`, `borderRadius`, `clipBehavior` |
| Border | `border`, `borderColor`, `borderWidth`, `dashed`, `dotted` (+ dash / dot sizes) |
| Shadow | `shadow`, `shadows` |
| Interaction | `onTap`, `onLongPress`, `ripple`, `disabled`, `loading` |
| Animation / layout | `animated`, `duration`, `curve`, `alignment`, `safeArea` |

```dart
QuickContainer(
  shape: .circle,
  p: AppSpacing.sm,
  color: context.colors.surface,
  borderColor: context.colors.primary,
  borderWidth: 0.2,
  onTap: onPressed,
  child: Icon(Icons.notifications_outlined, size: AppSizes.iconMd),
)
```

---

## 5. Shared widgets (`shared/widgets/`)

| Group | Widget | Use for |
|---|---|---|
| `buttons/` | `AppButton` | every button. `type`: `primary`, `secondaryPrimary`, `secondaryOff`, `text`, `success`, `warning`, `info`, `danger`; `size`: `small`, `normal`, `medium`, `large`; `leading`, `trailing`, `isLoading`, `isFlexible` |
| `booking/` | `BookingSlotSelector`, `BookingLocationField` | multi-date horizontal selector, time slot builder, hour stepper, selected slots summary, and booking location picker |
| | `back_button.dart` | consistent back navigation |
| `inputs/` | `AppTextField` | every text input (password toggle, prefixes, phone prefix, formatters) |
| | `AppDropdown` | single choice from a list |
| | `AppMediaPickerSheet` | pick photo / file (camera, gallery, files) |
| | `AppAddressPickerSheet` | address search and pick |
| | `DocumentUploadCard` | upload slot for a required document with status |
| `misc/` | `UserAvatar` | round photo of an account, person icon when there is none |
| `misc/` | `AppFieldLabel` | label above an input (required / optional marker) |
| | `AppRichText` + `AppTextSpan` | mixed-style text and inline links (never raw `RichText`) |
| | `AppExpandableText`, `AppShowMoreText` | long text with "read more" |
| | `skeleton_effect.dart` | skeleton loading |
| `sections/` | `AppDetailPage`, `AppDetailHeader`, `AppDetailSection`, `AppDetailLink`, `AppDetailColumns` | every admin details view, opened with `AppSidePanel.showDetails` |
| `sections/` | `AppAppBar` | every app bar (`AppAppBar.transparent`, `alignTitle`, back icon, notification bell) |
| | `AppImage` | network / asset / file / SVG / memory images with placeholder and error state |
| | `WrapperCard` | standard card shell |
| `navigation/` | `AppTabBar` + `AppTabItem` | tab bars, `AppTabBarType.pill` / `.underline` |
| `feedbacks/` | `AppSnackbar` | `.success`, `.error`, `.info`, `.warning` messages |
| | `AppPopup` | confirmations: `.show`, `.showDeleteConfirmation`, `.showLogoutConfirmation`, `.showWarning`, `.showSuccess`, `.showCustom`, … returns `PopupResult` |
| | `AppDialogs`, `AppSheet` | dialogs and bottom sheets with the standard header |
| | `AppFilePreviewSheet` | preview images / PDFs |
| `selection/` | `SelectionController`, `AppSelectableCard`, `AppSelectableChip`, `AppRemovableChip` | single / multi selection |
| `pagination/` | `AppPagination` + `PaginationController` + `PaginationState` | paged lists with pull-to-refresh, infinite scroll, skeleton, empty / error |
| `state/` | `AppStateView.loading / empty / error / noResults` | full-area states |

Shared functionality modules (`shared/functionalities/`):
- `connectivity/`: `ConnectivityCubit`, `NoInternetBanner`.
- `language/`: `LanguageCubit`, `LanguageType`.
- `location-and-phone-code/`: country, state, city and phone-code pickers.

Shared models and state helpers:
- `shared/models/record_owner.model.dart`: `RecordOwner` (`AccountOwner` / `ManagedBodyguardOwner`) for rows owned by a user or a company-managed bodyguard.
- `shared/bloc/pagination/`: `PaginatedBloc<T, F>`, `PaginatedState`, `Pagination*` events (mobile app).

---

## 6. Admin-only (`guardup_admin/lib/`)

- `shared/widgets/table/`: `AdminTableBuilder<T>` with filter bar, top bar, footer, desktop / mobile / skeleton views. Use it for every list screen.
- `shared/widgets/admin_layout/`: `AdminScaffold` (page shell with side navigation), `AdminPageBody`, command palette.
- `shared/widgets/inputs/`: also `AppPinInput`, `AppRadio`, `AppMediaPickerCard`.
- `shared/widgets/buttons/app_icon_button.dart`, `editor/`, `dashboard/`, `permission/`.
- `AppFieldLabel(tooltip:)`: an "i" icon after the label that explains where a value is used. Use it for settings titles and fields.
- `shared/controllers/`: `pagination.controller.dart`, `selection.controller.dart`.
- `core/constants/app_layout.dart` (breakpoints), `app_strings.dart`.
- `core/extensions/riverpod.extension.dart`, `widget.extension.dart`, `menu.extension.dart`.

---

## 7. When something is missing

1. Can an existing widget take one more parameter instead? Prefer that.
2. Needed by one feature only? Build it in `features/<f>/presentation/widgets/`, using tokens and extensions.
3. Needed by two or more features? Put it in `shared/widgets/<group>/` and add it to this page.
4. A new spacing / size / radius / duration value? Add the token to `core/constants/` and to §1 of this page.

## Admin table filter chips

Each management screen takes its chips from a `<Name>FilterChips.list()` class in `features/<f>/presentation/models/<name>.filter_chips.dart`, not from a list written in the screen. Shared sets live in `shared/widgets/table/` (`ActiveFilterChips`).
