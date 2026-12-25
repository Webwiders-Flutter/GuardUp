import 'package:guardup_admin/shared/widgets/location-and-phone-code/services/phone_code_picker.services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/api/json_keys.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/settings_section.extension.dart';
import '/shared/widgets/sections/info_banner.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/models/admin_settings.model.dart';
import '../../di/admin_settings.providers.dart';
import '../controllers/admin_settings.controller.dart';
import '../models/settings_section.enum.dart';
import '../widgets/assistant_settings_card.dart';
import '../widgets/booking_settings_card.dart';
import '../widgets/document_settings_card.dart';
import '../widgets/fees_settings_card.dart';
import '../widgets/maintenance_settings_card.dart';
import '../widgets/mobile_apps_settings_card.dart';
import '../widgets/overview_section_card.dart';
import '../widgets/settings_header.dart';
import '../widgets/support_settings_card.dart';
import '../widgets/withdrawal_settings_card.dart';

/// Route `extra` asking the screen to show [section]. Not const on purpose:
/// every request is a new instance, so asking again switches again.
class SettingsSectionRequest {
  SettingsSectionRequest(this.section);

  final SettingsSection section;
}

/// Enterprise Admin Settings Screen.
///
/// Compliant with `rules.md` (Rules 2, 8, 11, 18, 21, 25, 27).
class AdminSettingsScreen extends ConsumerStatefulWidget {
  /// Route path of this screen.
  static const route = '/settings';

  const AdminSettingsScreen({super.key, this.sectionRequest});

  final SettingsSectionRequest? sectionRequest;

  @override
  ConsumerState<AdminSettingsScreen> createState() =>
      _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  // ── Provider & Controller Getters (Rule 25) ─────────────────────────────────
  ProviderListenable<AsyncValue<AdminSettingsModel>> get provider =>
      adminSettingsControllerProvider;
  AdminSettingsController get controller =>
      ref.read(adminSettingsControllerProvider.notifier);

  // ── Section State ───────────────────────────────────────────────────────────
  final ValueNotifier<SettingsSection> _currentSectionNotifier = ValueNotifier(
    SettingsSection.overview,
  );

  // ── Local Status Notifiers (Rule 18) ────────────────────────────────────────
  final ValueNotifier<bool> _hasUnsavedChangesNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _isSavingNotifier = ValueNotifier(false);

  // ── Form Keys for Validation ────────────────────────────────────────────────
  final GlobalKey<FormState> _feesFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _bookingsFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _withdrawalsFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _documentsFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _maintenanceFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _mobileAppsFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _supportFormKey = GlobalKey<FormState>();

  // ── Fees & Taxes Controllers ────────────────────────────────────────────────
  final TextEditingController _bodyguardFeeController = TextEditingController();
  final TextEditingController _companyFeeController = TextEditingController();
  final TextEditingController _adFeeController = TextEditingController();
  final ValueNotifier<bool> _showCompanyAdNotifier = ValueNotifier(true);
  final TextEditingController _adDurationDaysController =
      TextEditingController();
  final TextEditingController _adminCommissionPercentageController =
      TextEditingController();
  final TextEditingController _taxPercentageController =
      TextEditingController();
  final TextEditingController _minimumHourlyRateController =
      TextEditingController();
  final TextEditingController _maximumHourlyRateController =
      TextEditingController();

  // ── Bookings Controllers ────────────────────────────────────────────────────
  final TextEditingController _minimumBookingHoursController =
      TextEditingController();
  final TextEditingController _maxBookingDaysController =
      TextEditingController();
  // ── Withdrawals Controllers ─────────────────────────────────────────────────
  final TextEditingController _minWithdrawAmountController =
      TextEditingController();
  final TextEditingController _maxWithdrawAmountController =
      TextEditingController();
  final TextEditingController _maxPendingWithdrawRequestsController =
      TextEditingController();
  final TextEditingController _defaultStartHourController =
      TextEditingController();
  final TextEditingController _defaultEndHourController =
      TextEditingController();
  final TextEditingController _bookingExpiryReminderHoursController =
      TextEditingController();

  // ── Documents Controllers ───────────────────────────────────────────────────
  final TextEditingController _remindExpiryBeforeController =
      TextEditingController();
  final TextEditingController _extendedBufferDaysController =
      TextEditingController();

  // ── Maintenance Controllers ─────────────────────────────────────────────────
  final TextEditingController _maintenanceTitleController =
      TextEditingController();
  final TextEditingController _maintenanceMessageController =
      TextEditingController();
  final ValueNotifier<bool> _isUnderMaintenanceNotifier = ValueNotifier(false);

  // ── Mobile Apps Controllers ─────────────────────────────────────────────────
  final TextEditingController _latestIosVersionController =
      TextEditingController();
  final TextEditingController _minimumIosVersionController =
      TextEditingController();
  final TextEditingController _iosUpdateMessageController =
      TextEditingController();
  final TextEditingController _iosAppUrlController = TextEditingController();

  final TextEditingController _latestAndroidVersionController =
      TextEditingController();
  final TextEditingController _minimumAndroidVersionController =
      TextEditingController();
  final TextEditingController _androidUpdateMessageController =
      TextEditingController();
  final TextEditingController _androidAppUrlController =
      TextEditingController();
  final TextEditingController _deeplinkBaseUrlController =
      TextEditingController();

  // ── Support Controllers ─────────────────────────────────────────────────────
  final TextEditingController _supportEmailController = TextEditingController();
  final TextEditingController _supportCallPhoneController =
      TextEditingController();
  final ValueNotifier<String> _supportCallCountryCodeController = ValueNotifier(
    LocationPhoneCodeServices.defaultPhoneCountry.phoneCode,
  );
  final TextEditingController _supportWhatsappPhoneController =
      TextEditingController();
  final ValueNotifier<String> _supportWhatsappCountryCodeController =
      ValueNotifier(LocationPhoneCodeServices.defaultPhoneCountry.phoneCode);
  final TextEditingController _supportHoursController = TextEditingController();

  bool hasInit = false;

  @override
  void initState() {
    super.initState();
    final requested = widget.sectionRequest?.section;
    if (requested != null) _currentSectionNotifier.value = requested;
  }

  @override
  void didUpdateWidget(AdminSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final request = widget.sectionRequest;
    if (request == null || identical(request, oldWidget.sectionRequest)) return;
    // After the frame: switching can open the unsaved-changes popup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleSectionSwitch(request.section);
    });
  }

  @override
  void dispose() {
    _currentSectionNotifier.dispose();
    _hasUnsavedChangesNotifier.dispose();
    _isSavingNotifier.dispose();

    _isUnderMaintenanceNotifier.dispose();
    _maintenanceTitleController.dispose();
    _maintenanceMessageController.dispose();
    _bodyguardFeeController.dispose();
    _companyFeeController.dispose();
    _adFeeController.dispose();
    _adDurationDaysController.dispose();
    _showCompanyAdNotifier.dispose();
    _adminCommissionPercentageController.dispose();
    _taxPercentageController.dispose();
    _minimumHourlyRateController.dispose();
    _maximumHourlyRateController.dispose();
    _minimumBookingHoursController.dispose();
    _maxBookingDaysController.dispose();
    _minWithdrawAmountController.dispose();
    _maxWithdrawAmountController.dispose();
    _maxPendingWithdrawRequestsController.dispose();
    _defaultStartHourController.dispose();
    _defaultEndHourController.dispose();
    _remindExpiryBeforeController.dispose();
    _extendedBufferDaysController.dispose();
    _bookingExpiryReminderHoursController.dispose();

    _latestIosVersionController.dispose();
    _minimumIosVersionController.dispose();
    _iosUpdateMessageController.dispose();
    _iosAppUrlController.dispose();

    _latestAndroidVersionController.dispose();
    _minimumAndroidVersionController.dispose();
    _androidUpdateMessageController.dispose();
    _androidAppUrlController.dispose();
    _deeplinkBaseUrlController.dispose();

    _supportEmailController.dispose();
    _supportCallPhoneController.dispose();
    _supportCallCountryCodeController.dispose();
    _supportWhatsappPhoneController.dispose();
    _supportWhatsappCountryCodeController.dispose();
    _supportHoursController.dispose();

    super.dispose();
  }

  // ── Field Synchronization ───────────────────────────────────────────────────

  void _syncControllersWithModel(AdminSettingsModel model) {
    _maintenanceTitleController.text = model.maintenanceTitle ?? '';
    _maintenanceMessageController.text = model.maintenanceMessage ?? '';
    _bodyguardFeeController.text = model.bodyguardFee.toStringAsFixed(2);
    _companyFeeController.text = model.companyFee.toStringAsFixed(2);
    _adFeeController.text = model.adFee.toStringAsFixed(2);
    _adDurationDaysController.text = model.adDurationDays.toString();
    _showCompanyAdNotifier.value = model.showCompanyAd;
    _adminCommissionPercentageController.text = model.adminCommissionPercentage
        .toStringAsFixed(2);
    _taxPercentageController.text = model.taxPercentage.toStringAsFixed(2);
    _minimumHourlyRateController.text = model.minimumHourlyRate.toStringAsFixed(
      2,
    );
    _maximumHourlyRateController.text = model.maximumHourlyRate.toStringAsFixed(
      2,
    );
    _minimumBookingHoursController.text = model.minimumBookingHours.toString();
    _maxBookingDaysController.text = model.maxBookingDays.toString();
    _minWithdrawAmountController.text = model.minWithdrawAmount.toStringAsFixed(
      2,
    );
    _maxWithdrawAmountController.text = model.maxWithdrawAmount.toStringAsFixed(
      2,
    );
    _maxPendingWithdrawRequestsController.text = model
        .maxPendingWithdrawRequests
        .toString();
    _defaultStartHourController.text = model.defaultStartHour.toString();
    _defaultEndHourController.text = model.defaultEndHour.toString();
    _remindExpiryBeforeController.text = model.remindExpiryBefore.toString();
    _extendedBufferDaysController.text = model.extendedBufferDays.toString();
    _bookingExpiryReminderHoursController.text = model
        .bookingExpiryReminderHours
        .toString();
    _isUnderMaintenanceNotifier.value = model.isUnderMaintenance;

    _latestIosVersionController.text = model.latestIosVersion;
    _minimumIosVersionController.text = model.minimumIosVersion;
    _iosUpdateMessageController.text = model.updateMessageIos ?? '';
    _iosAppUrlController.text = model.iosAppUrl ?? '';

    _latestAndroidVersionController.text = model.latestAndroidVersion;
    _minimumAndroidVersionController.text = model.minimumAndroidVersion;
    _androidUpdateMessageController.text = model.updateMessageAndroid ?? '';
    _androidAppUrlController.text = model.androidAppUrl ?? '';
    _deeplinkBaseUrlController.text = model.deeplinkBaseUrl ?? '';

    _supportEmailController.text = model.supportEmail;
    final (callCode, callPhone) = _parsePhoneNumber(
      model.supportCallPhoneNumber,
    );
    _supportCallCountryCodeController.value = callCode;
    _supportCallPhoneController.text = callPhone;

    final (waCode, waPhone) = _parsePhoneNumber(
      model.supportWhatsappPhoneNumber,
    );
    _supportWhatsappCountryCodeController.value = waCode;
    _supportWhatsappPhoneController.text = waPhone;
    _supportHoursController.text = model.supportHours ?? '';

    _hasUnsavedChangesNotifier.value = false;
  }

  (String, String) _parsePhoneNumber(String raw) {
    final clean = raw.replaceAll('+', '').trim();
    if (clean.isEmpty) {
      return (LocationPhoneCodeServices.defaultPhoneCountry.phoneCode, '');
    }

    final parsed = raw.parseE164Phone();
    if (parsed.phoneCode.isNotEmpty && parsed.phoneNumber.isNotEmpty) {
      return (parsed.phoneCode, parsed.phoneNumber);
    }

    if (clean.contains(' ')) {
      final parts = clean.split(' ');
      final code = parts.first.trim();
      final number = parts.sublist(1).join('').trim();
      return (
        code.isNotEmpty
            ? code
            : LocationPhoneCodeServices.defaultPhoneCountry.phoneCode,
        number,
      );
    }

    if (clean.length > 10) {
      final regions = LocationPhoneCodeServices.phoneCountries.value.values;
      for (final r in regions) {
        if (clean.startsWith(r.phoneCode)) {
          final number = clean.substring(r.phoneCode.length);
          if (number.length >= 7) {
            return (r.phoneCode, number);
          }
        }
      }
      if (clean.startsWith('91')) {
        return ('91', clean.substring(2));
      }
    }

    return (LocationPhoneCodeServices.defaultPhoneCountry.phoneCode, clean);
  }

  void _markDirty() {
    if (!_hasUnsavedChangesNotifier.value) {
      _hasUnsavedChangesNotifier.value = true;
    }
  }

  // ── Section Switching with Guard ────────────────────────────────────────────

  Future<void> _handleSectionSwitch(SettingsSection targetSection) async {
    if (targetSection == _currentSectionNotifier.value) return;

    if (!_hasUnsavedChangesNotifier.value) {
      _currentSectionNotifier.value = targetSection;
      return;
    }

    final result = await AppPopup.show(
      context: context,
      title: 'Unsaved Changes Detected',
      message: 'You have unsaved changes in settings. Would you like to save them before switching sections, or discard them?',
      variant: PopupVariant.warning,
      icon: Icons.warning_amber_rounded,
      buttons: [
        AppButton(
          text: 'Cancel',
          type: ButtonType.secondaryOff,
          onPressed: () =>
              context.pop(const PopupResult(action: PopupAction.dismiss)),
        ),
        AppButton(
          text: 'Discard & Switch',
          type: ButtonType.danger,
          onPressed: () =>
              context.pop(const PopupResult(action: PopupAction.cancel)),
        ),
        AppButton(
          text: 'Save & Switch',
          type: ButtonType.primary,
          leading: const Icon(Icons.save_rounded, size: AppSpacing.lg),
          onPressed: () =>
              context.pop(const PopupResult(action: PopupAction.confirm)),
        ),
      ],
    );

    if (result == null || result.action == PopupAction.dismiss) {
      return;
    }

    if (result.action == PopupAction.confirm) {
      final success = await _handleSave();
      if (!success) return;
    } else if (result.action == PopupAction.cancel) {
      final current = ref.read(provider).value;
      if (current != null) {
        _syncControllersWithModel(current);
      }
    }

    _currentSectionNotifier.value = targetSection;
  }

  // ── Save Action ─────────────────────────────────────────────────────────────

  Future<bool> _handleSave() async {
    // ── Form & Field Validations ──
    // Only the open section's form is mounted; the others return null.
    final formsValid = [
      _feesFormKey,
      _bookingsFormKey,
      _withdrawalsFormKey,
      _documentsFormKey,
      _maintenanceFormKey,
      _mobileAppsFormKey,
      _supportFormKey,
    ].every((key) => key.currentState?.validate() ?? true);

    if (!formsValid) {
      AppSnackbar.show(
        message: 'Please correct the validation errors before saving.',
        type: SnackbarType.error,
      );
      return false;
    }

    final latestAndroid = _latestAndroidVersionController.text.trim();
    final minAndroid = _minimumAndroidVersionController.text.trim();
    if (Validators.compareSemver(minAndroid, latestAndroid) > 0) {
      AppSnackbar.show(
        message:
            'Minimum Android version ($minAndroid) cannot be higher than Latest version ($latestAndroid).',
        type: SnackbarType.error,
      );
      return false;
    }

    final latestIos = _latestIosVersionController.text.trim();
    final minIos = _minimumIosVersionController.text.trim();
    if (Validators.compareSemver(minIos, latestIos) > 0) {
      AppSnackbar.show(
        message:
            'Minimum iOS version ($minIos) cannot be higher than Latest version ($latestIos).',
        type: SnackbarType.error,
      );
      return false;
    }

    final startHour =
        int.tryParse(_defaultStartHourController.text.trim()) ?? 10;
    final endHour = int.tryParse(_defaultEndHourController.text.trim()) ?? 19;

    if (startHour < 0 || startHour > 23) {
      AppSnackbar.show(
        message:
            'Default start hour must be between 0 (midnight) and 23 (11 PM).',
        type: SnackbarType.error,
      );
      return false;
    }

    if (endHour < 1 || endHour > 24) {
      AppSnackbar.show(
        message: 'Default end hour must be between 1 and 24.',
        type: SnackbarType.error,
      );
      return false;
    }

    if (endHour <= startHour) {
      AppSnackbar.show(
        message:
            'Default end hour ($endHour:00) must be later than start hour ($startHour:00).',
        type: SnackbarType.error,
      );
      return false;
    }

    final remindExpiryBefore = int.tryParse(
      _remindExpiryBeforeController.text.trim(),
    );
    final extendedBufferDays = int.tryParse(
      _extendedBufferDaysController.text.trim(),
    );
    final bookingExpiryReminderHours = int.tryParse(
      _bookingExpiryReminderHoursController.text.trim(),
    );
    if (remindExpiryBefore == null || remindExpiryBefore < 0) {
      AppSnackbar.show(
        message: 'Remind Before Expiry must be a whole number, 0 or more.',
        type: SnackbarType.error,
      );
      return false;
    }
    if (extendedBufferDays == null || extendedBufferDays < 0) {
      AppSnackbar.show(
        message: 'Buffer Days After Expiry must be a whole number, 0 or more.',
        type: SnackbarType.error,
      );
      return false;
    }
    if (bookingExpiryReminderHours == null || bookingExpiryReminderHours < 0) {
      AppSnackbar.show(
        message: 'Pending booking reminder must be a whole number of hours, 0 or more.',
        type: SnackbarType.error,
      );
      return false;
    }

    _isSavingNotifier.value = true;

    try {
      final payload = <String, dynamic>{
        'is_under_maintenance': _isUnderMaintenanceNotifier.value,
        'maintenance_title': _maintenanceTitleController.text.trim(),
        'maintenance_message': _maintenanceMessageController.text.trim(),
        JsonKeys.remindExpiryBefore: remindExpiryBefore,
        JsonKeys.extendedBufferDays: extendedBufferDays,
        JsonKeys.bookingExpiryReminderHours: bookingExpiryReminderHours,
        'bodyguard_fee':
            double.tryParse(_bodyguardFeeController.text.trim()) ?? 0.0,
        'company_fee':
            double.tryParse(_companyFeeController.text.trim()) ?? 0.0,
        JsonKeys.adFee: double.tryParse(_adFeeController.text.trim()) ?? 0.0,
        JsonKeys.showCompanyAd: _showCompanyAdNotifier.value,
        JsonKeys.adDurationDays:
            int.tryParse(_adDurationDaysController.text.trim()) ?? 7,
        JsonKeys.adminCommissionPercentage:
            double.tryParse(_adminCommissionPercentageController.text.trim()) ??
            0.0,
        JsonKeys.taxPercentage:
            double.tryParse(_taxPercentageController.text.trim()) ?? 0.0,
        JsonKeys.minimumHourlyRate:
            double.tryParse(_minimumHourlyRateController.text.trim()) ?? 0.0,
        JsonKeys.maximumHourlyRate:
            double.tryParse(_maximumHourlyRateController.text.trim()) ?? 0.0,
        JsonKeys.minimumBookingHours:
            int.tryParse(_minimumBookingHoursController.text.trim()) ?? 1,
        JsonKeys.maxBookingDays:
            int.tryParse(_maxBookingDaysController.text.trim()) ?? 90,
        JsonKeys.minWithdrawAmount:
            double.tryParse(_minWithdrawAmountController.text.trim()) ?? 10.0,
        JsonKeys.maxWithdrawAmount:
            double.tryParse(_maxWithdrawAmountController.text.trim()) ?? 5000.0,
        JsonKeys.maxPendingWithdrawRequests:
            int.tryParse(_maxPendingWithdrawRequestsController.text.trim()) ??
            1,
        JsonKeys.defaultStartHour: startHour,
        JsonKeys.defaultEndHour: endHour,
        'latest_ios_version': _latestIosVersionController.text.trim(),
        'minimum_ios_version': _minimumIosVersionController.text.trim(),
        'update_message_ios': _iosUpdateMessageController.text.trim(),
        'ios_app_url': _iosAppUrlController.text.trim(),
        'latest_android_version': _latestAndroidVersionController.text.trim(),
        'minimum_android_version': _minimumAndroidVersionController.text.trim(),
        'update_message_android': _androidUpdateMessageController.text.trim(),
        'android_app_url': _androidAppUrlController.text.trim(),
        JsonKeys.deeplinkBaseUrl: _deeplinkBaseUrlController.text
            .trim()
            .replaceAll(RegExp(r'/+$'), ''),
        'support_email': _supportEmailController.text.trim(),
        'support_call_phone_number':
            _supportCallPhoneController.text.trim().isNotEmpty
            ? _supportCallPhoneController.text.trim().toE164(
                countryCode: _supportCallCountryCodeController.value.isNotEmpty
                    ? _supportCallCountryCodeController.value
                    : LocationPhoneCodeServices.defaultPhoneCountry.phoneCode,
              )
            : '',
        'support_whatsapp_phone_number':
            _supportWhatsappPhoneController.text.trim().isNotEmpty
            ? _supportWhatsappPhoneController.text.trim().toE164(
                countryCode:
                    _supportWhatsappCountryCodeController.value.isNotEmpty
                    ? _supportWhatsappCountryCodeController.value
                    : LocationPhoneCodeServices.defaultPhoneCountry.phoneCode,
              )
            : '',
        'support_hours': _supportHoursController.text.trim(),
      };

      await controller.updateSettings(payload);

      if (!mounted) return false;
      _isSavingNotifier.value = false;
      _hasUnsavedChangesNotifier.value = false;

      AppSnackbar.show(
        message: 'Settings updated and published successfully',
        type: SnackbarType.success,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      _isSavingNotifier.value = false;

      final message = e is ApiException
          ? e.message
          : 'Failed to save settings: $e';
      AppSnackbar.show(message: message, type: SnackbarType.error);
      return false;
    }
  }

  void _handleDiscard() {
    final current = ref.read(provider).value;
    if (current != null) {
      _syncControllersWithModel(current);
      AppSnackbar.show(
        message: 'Modifications discarded',
        type: SnackbarType.info,
      );
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final asyncSettings = ref.watch(provider);
    final canViewSettings = ref.can(
      PermissionResource.settings,
      PermissionAction.read,
    );
    // Tabs this role may open; a tab is editable only with update on the
    // resource it belongs to (e.g. Bookings for the booking settings).
    final tabs = [
      for (final section in SettingsSection.visible)
        if (ref.canViewSection(section)) section,
    ];

    return Scaffold(
      backgroundColor: colors.backgroundLight,
      body: SafeArea(
        child: asyncSettings.when(
          loading: () =>
              const Center(child: CircularProgressIndicator.adaptive()),
          error: (err, stack) => Center(
            child: AppStateView.error(
              message: 'Failed to load system settings',
              subtitle: err is ApiException ? err.message : err.toString(),
              actionText: 'Retry',
              onAction: () => controller.refreshSettings(),
            ),
          ),
          data: (settings) {
            if (!hasInit) {
              _syncControllersWithModel(settings);
              hasInit = true;
            }
            if (!canViewSettings) {
              return const Center(
                child: AppStateView.unauthorized(
                  message: 'No access',
                  subtitle: 'Your role cannot view the settings.',
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => controller.refreshSettings(),
              color: colors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxl,
                  vertical: AppSpacing.xl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Top Header with Actions ──
                        SettingsHeader(
                          settings: settings,
                          hasUnsavedChangesNotifier: _hasUnsavedChangesNotifier,
                          isSavingNotifier: _isSavingNotifier,
                          onSave: _handleSave,
                          onDiscard: _handleDiscard,
                          onRefresh: () => controller.refreshSettings(),
                        ),

                        AppSpacing.lg.h,

                        // ── Section Tabs ──
                        ValueListenableBuilder<SettingsSection>(
                          valueListenable: _currentSectionNotifier,
                          builder: (context, currentSection, _) {
                            return AppTabBar.pills(
                              selectedIndex: tabs
                                  .indexOf(currentSection)
                                  .clamp(0, tabs.length - 1),
                              items: tabs.map((section) {
                                return AppTabItem(
                                  tabName: section.label,
                                  icon: section.icon,
                                  selectedIcon: section.selectedIcon,
                                );
                              }).toList(),
                              onTap: (index) =>
                                  _handleSectionSwitch(tabs[index]),
                            );
                          },
                        ),

                        AppSpacing.xl.h,

                        // ── Active Section Content ──
                        ValueListenableBuilder<SettingsSection>(
                          valueListenable: _currentSectionNotifier,
                          builder: (context, requested, _) {
                            final currentSection = tabs.contains(requested)
                                ? requested
                                : SettingsSection.overview;
                            final editable = ref.canEditSection(currentSection);
                            Widget content() {
                              switch (currentSection) {
                                case SettingsSection.overview:
                                  return OverviewSectionCard(
                                    settings: settings,
                                    onNavigateToSection: _handleSectionSwitch,
                                    sections: tabs.toSet(),
                                  );

                                case SettingsSection.fees:
                                  return FeesSettingsCard(
                                    formKey: _feesFormKey,
                                    bodyguardFeeController:
                                        _bodyguardFeeController,
                                    companyFeeController: _companyFeeController,
                                    adFeeController: _adFeeController,
                                    showCompanyAdNotifier:
                                        _showCompanyAdNotifier,
                                    minimumHourlyRateController:
                                        _minimumHourlyRateController,
                                    maximumHourlyRateController:
                                        _maximumHourlyRateController,
                                    adminCommissionPercentageController:
                                        _adminCommissionPercentageController,
                                    taxPercentageController:
                                        _taxPercentageController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.bookings:
                                  return BookingSettingsCard(
                                    formKey: _bookingsFormKey,
                                    minimumBookingHoursController:
                                        _minimumBookingHoursController,
                                    maxBookingDaysController:
                                        _maxBookingDaysController,
                                    defaultStartHourController:
                                        _defaultStartHourController,
                                    defaultEndHourController:
                                        _defaultEndHourController,
                                    bookingExpiryReminderHoursController:
                                        _bookingExpiryReminderHoursController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.withdrawals:
                                  return WithdrawalSettingsCard(
                                    formKey: _withdrawalsFormKey,
                                    minWithdrawAmountController:
                                        _minWithdrawAmountController,
                                    maxWithdrawAmountController:
                                        _maxWithdrawAmountController,
                                    maxPendingWithdrawRequestsController:
                                        _maxPendingWithdrawRequestsController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.documents:
                                  return DocumentSettingsCard(
                                    formKey: _documentsFormKey,
                                    remindExpiryBeforeController:
                                        _remindExpiryBeforeController,
                                    extendedBufferDaysController:
                                        _extendedBufferDaysController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.maintenance:
                                  return MaintenanceSettingsCard(
                                    formKey: _maintenanceFormKey,
                                    titleController:
                                        _maintenanceTitleController,
                                    messageController:
                                        _maintenanceMessageController,
                                    isUnderMaintenanceNotifier:
                                        _isUnderMaintenanceNotifier,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.mobileApps:
                                  return MobileAppsSettingsCard(
                                    formKey: _mobileAppsFormKey,
                                    latestIosVersionController:
                                        _latestIosVersionController,
                                    minimumIosVersionController:
                                        _minimumIosVersionController,
                                    iosUpdateMessageController:
                                        _iosUpdateMessageController,
                                    iosAppUrlController: _iosAppUrlController,
                                    latestAndroidVersionController:
                                        _latestAndroidVersionController,
                                    minimumAndroidVersionController:
                                        _minimumAndroidVersionController,
                                    androidUpdateMessageController:
                                        _androidUpdateMessageController,
                                    androidAppUrlController:
                                        _androidAppUrlController,
                                    deeplinkBaseUrlController:
                                        _deeplinkBaseUrlController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.support:
                                  return SupportSettingsCard(
                                    formKey: _supportFormKey,
                                    emailController: _supportEmailController,
                                    callPhoneController:
                                        _supportCallPhoneController,
                                    callCountryCodeController:
                                        _supportCallCountryCodeController,
                                    whatsappPhoneController:
                                        _supportWhatsappPhoneController,
                                    whatsappCountryCodeController:
                                        _supportWhatsappCountryCodeController,
                                    hoursController: _supportHoursController,
                                    onChanged: _markDirty,
                                  );

                                case SettingsSection.assistant:
                                  return const AssistantSettingsCard();
                              }
                            }

                            // Overview only links to other tabs, so it
                            // stays usable.
                            final locked =
                                !editable &&
                                currentSection != SettingsSection.overview;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (locked) ...[
                                  const InfoBanner(
                                    iconData: Icons.lock_outline_rounded,
                                    heading: 'View-only access',
                                    description: 'Your role can see these settings but not change them.',
                                  ),
                                  AppSpacing.lg.h,
                                ],
                                AbsorbPointer(
                                  absorbing: locked,
                                  child: content(),
                                ),
                              ],
                            );
                          },
                        ),

                        AppSpacing.xxxl.h,
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
