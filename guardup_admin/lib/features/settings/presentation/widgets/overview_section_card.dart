import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/shared/widgets/buttons/app_button.dart';
import '../../data/models/admin_settings.model.dart';
import '../models/settings_section.enum.dart';

/// Executive overview card displaying a high-level snapshot of all platform settings.
class OverviewSectionCard extends StatelessWidget {
  final AdminSettingsModel settings;
  final ValueChanged<SettingsSection> onNavigateToSection;

  /// Tabs the admin may open. Snapshots of the others are left out.
  final Set<SettingsSection> sections;

  const OverviewSectionCard({
    super.key,
    required this.settings,
    required this.onNavigateToSection,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final bookingsAndWithdrawals = <Widget>[
          if (sections.contains(SettingsSection.bookings))
            _buildBookingsSnapshot(context),
          if (sections.contains(SettingsSection.withdrawals))
            _buildWithdrawalsSnapshot(context),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Section 1: Maintenance Status Hero Card ──
            _buildMaintenanceHero(context),

            AppSpacing.xl.h,

            // ── Section 2: Mobile Apps Snapshot & Support Snapshot ──
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildMobileAppsSnapshot(context)),
                  AppSpacing.xl.w,
                  Expanded(
                    child: sections.contains(SettingsSection.support)
                        ? _buildSupportSnapshot(context)
                        : const SizedBox.shrink(),
                  ),
                ],
              )
            else ...[
              _buildMobileAppsSnapshot(context),
              if (sections.contains(SettingsSection.support)) ...[
                AppSpacing.lg.h,
                _buildSupportSnapshot(context),
              ],
            ],

            AppSpacing.xl.h,

            // ── Section 3: Fees, Bookings & Documents ──
            if (sections.contains(SettingsSection.fees)) ...[
              _buildFeesSnapshot(context),
              AppSpacing.xl.h,
            ],

            if (bookingsAndWithdrawals.isNotEmpty) ...[
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      if (i > 0) AppSpacing.xl.w,
                      Expanded(
                        child: i < bookingsAndWithdrawals.length
                            ? bookingsAndWithdrawals[i]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                )
              else
                for (var i = 0; i < bookingsAndWithdrawals.length; i++) ...[
                  if (i > 0) AppSpacing.lg.h,
                  bookingsAndWithdrawals[i],
                ],
              AppSpacing.xl.h,
            ],

            if (sections.contains(SettingsSection.documents)) ...[
              _buildDocumentsSnapshot(context),
              AppSpacing.xl.h,
            ],
          ],
        );
      },
    );
  }

  Widget _buildMaintenanceHero(BuildContext context) {
    final colors = context.colors;
    final isMaintenance = settings.isUnderMaintenance;

    return QuickContainer(
      p: AppSpacing.xl,
      radius: AppRadius.lg,
      color: isMaintenance
          ? colors.error.withValues(alpha: 0.05)
          : colors.success.withValues(alpha: 0.05),
      border: Border.all(
        color: isMaintenance
            ? colors.error.withValues(alpha: 0.3)
            : colors.success.withValues(alpha: 0.3),
        width: 1.5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isMaintenance
                      ? colors.error.withValues(alpha: 0.15)
                      : colors.success.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isMaintenance
                      ? Icons.warning_amber_rounded
                      : Icons.verified_user_outlined,
                  size: AppSpacing.xxl,
                  color: isMaintenance ? colors.error : colors.success,
                ),
              ),
              AppSpacing.lg.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMaintenance
                          ? 'Emergency Maintenance Active'
                          : 'Platform Operating Normally',
                      style: context.textTheme.titleSmall?.bold().colour(
                        isMaintenance ? colors.error : colors.success,
                      ),
                    ),
                    AppSpacing.xs.h,
                    Text(
                      isMaintenance
                          ? (settings.maintenanceTitle ??
                                'App Under Maintenance')
                          : 'Customer apps, bodyguard personnel & security companies are live.',
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.md.w,
              // Switch
              AppButton(
                fullWidth: false,
                text: 'Manage Maintenance Notice',
                type: ButtonType.secondaryOff,
                size: ButtonSize.small,
                leading: const Icon(Icons.edit_rounded, size: AppSpacing.md),
                onPressed: () =>
                    onNavigateToSection(SettingsSection.maintenance),
              ),
            ],
          ),

          if (isMaintenance &&
              settings.maintenanceMessage?.trim().isNotEmpty == true) ...[
            AppSpacing.md.h,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: colors.error.withValues(alpha: 0.2)),
              ),
              child: Text(
                settings.maintenanceMessage!,
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileAppsSnapshot(BuildContext context) {
    final colors = context.colors;

    return QuickContainer(
      p: AppSpacing.xl,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight.withValues(alpha: 0.8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.system_update_rounded,
                size: AppSpacing.xl,
                color: colors.primary,
              ),
              AppSpacing.md.w,
              Expanded(
                child: Text(
                  'Mobile Releases',
                  style: context.textTheme.titleMedium?.semiBold().colour(
                    colors.onSurface,
                  ),
                ),
              ),
              AppButton(
                fullWidth: false,
                text: 'Edit',
                type: ButtonType.text,
                size: ButtonSize.small,
                onPressed: () =>
                    onNavigateToSection(SettingsSection.mobileApps),
              ),
            ],
          ),

          AppSpacing.lg.h,

          // iOS Row
          _buildReleaseRow(
            context,
            icon: Icons.apple_rounded,
            platformName: 'Apple iOS',
            latestVersion: settings.latestIosVersion,
            minVersion: settings.minimumIosVersion,
            updateMessage: settings.updateMessageIos,
            url: settings.iosAppUrl,
          ),

          AppSpacing.md.h,
          const Divider(height: 1),
          AppSpacing.md.h,

          // Android Row
          _buildReleaseRow(
            context,
            icon: Icons.android_rounded,
            platformName: 'Google Android',
            latestVersion: settings.latestAndroidVersion,
            minVersion: settings.minimumAndroidVersion,
            updateMessage: settings.updateMessageAndroid,
            url: settings.androidAppUrl,
          ),
        ],
      ),
    );
  }

  Widget _buildReleaseRow(
    BuildContext context, {
    required IconData icon,
    required String platformName,
    required String latestVersion,
    required String minVersion,
    String? updateMessage,
    String? url,
  }) {
    final colors = context.colors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppSpacing.xxl, color: colors.onSurface),
        AppSpacing.md.w,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                platformName,
                style: context.textTheme.bodyMedium?.semiBold().colour(
                  colors.onSurface,
                ),
              ),
              AppSpacing.xs.h,
              Text(
                'Latest: v$latestVersion • Minimum: v$minVersion',
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
              if (updateMessage != null && updateMessage.trim().isNotEmpty) ...[
                AppSpacing.xs.h,
                Text(
                  updateMessage,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodySmall?.colour(
                    colors.onSurfaceSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (url != null && url.isNotEmpty)
          AppButton.outline(
            size: .small,
            type: .primary,
            tooltip: 'Open Store Page',
            icon: Icons.open_in_new_rounded,
            onPressed: () => AppLauncher.openWebsite(url),
          ),
      ],
    );
  }

  Widget _buildSupportSnapshot(BuildContext context) {
    final colors = context.colors;

    return QuickContainer(
      p: AppSpacing.xl,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight.withValues(alpha: 0.8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.support_agent_rounded,
                size: AppSpacing.xl,
                color: colors.secondary,
              ),
              AppSpacing.md.w,
              Expanded(
                child: Text(
                  'Support & Help Desk',
                  style: context.textTheme.titleMedium?.semiBold().colour(
                    colors.onSurface,
                  ),
                ),
              ),
              AppButton(
                fullWidth: false,
                text: 'Edit',
                type: ButtonType.text,
                size: ButtonSize.small,
                onPressed: () => onNavigateToSection(SettingsSection.support),
              ),
            ],
          ),

          AppSpacing.lg.h,

          // Email
          _buildSupportItem(
            context,
            icon: Icons.mail_outline_rounded,
            label: 'Support Email',
            value: settings.supportEmail,
            onTap: () => AppLauncher.sendEmail(email: settings.supportEmail),
          ),

          AppSpacing.md.h,

          // Voice Call
          _buildSupportItem(
            context,
            icon: Icons.phone_outlined,
            label: 'Helpline Phone',
            value: settings.supportCallPhoneNumber,
            onTap: () => AppLauncher.callPhone(settings.supportCallPhoneNumber),
          ),

          AppSpacing.md.h,

          // WhatsApp
          _buildSupportItem(
            context,
            icon: Icons.chat_bubble_outline_rounded,
            label: 'WhatsApp Support',
            value: settings.supportWhatsappPhoneNumber,
            onTap: () => AppLauncher.openWhatsApp(
              phone: settings.supportWhatsappPhoneNumber,
            ),
          ),

          if (settings.supportHours != null &&
              settings.supportHours!.isNotEmpty) ...[
            AppSpacing.md.h,
            Text(
              'Operating Hours: ${settings.supportHours}',
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSupportItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;

    return Row(
      children: [
        Icon(icon, size: AppSpacing.lg, color: colors.onSurfaceSecondary),
        AppSpacing.md.w,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: context.textTheme.labelSmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
              Text(
                value,
                style: context.textTheme.bodyMedium?.medium().colour(
                  colors.onSurface,
                ),
              ),
            ],
          ),
        ),
        AppButton.outline(
          size: .small,
          type: .primary,
          tooltip: 'Test Contact',
          icon: Icons.launch_rounded,
          onPressed: onTap,
        ),
      ],
    );
  }

  Widget _buildFeesSnapshot(BuildContext context) {
    final colors = context.colors;
    return _buildMetricsSnapshot(
      context,
      icon: Icons.payments_outlined,
      title: 'Fees & Taxes',
      description:
          'Registration fees, advertisements, rate limits, commission and tax.',
      section: SettingsSection.fees,
      metrics: [
        _buildFeeMetricCard(
          context,
          label: 'Bodyguard Fee',
          value: settings.bodyguardFee.toUsdAmount,
          valueColor: colors.primary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Company Fee',
          value: settings.companyFee.toUsdAmount,
          valueColor: colors.primary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Company Ads in App',
          value: settings.showCompanyAd ? 'Shown' : 'Hidden',
          valueColor: settings.showCompanyAd ? colors.success : colors.warning,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Advertisement Fee (per day)',
          value: settings.adFee.toUsdAmount,
          valueColor: colors.primary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Admin Commission',
          value: '${settings.adminCommissionPercentage.toStringAsFixed(2)}%',
          valueColor: colors.secondary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Tax / GST',
          value: '${settings.taxPercentage.toStringAsFixed(2)}%',
          valueColor: colors.secondary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Min Hourly Rate',
          value: _rateLimit(settings.minimumHourlyRate),
          valueColor: colors.info,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Max Hourly Rate',
          value: _rateLimit(settings.maximumHourlyRate),
          valueColor: colors.info,
        ),
      ],
    );
  }

  String _rateLimit(double rate) => rate > 0 ? rate.toUsdAmount : 'No limit';

  Widget _buildBookingsSnapshot(BuildContext context) {
    final colors = context.colors;
    final reminderHours = settings.bookingExpiryReminderHours;
    return _buildMetricsSnapshot(
      context,
      icon: Icons.event_note_outlined,
      title: 'Bookings',
      description: 'Booking hours and pending booking reminder.',
      section: SettingsSection.bookings,
      metrics: [
        _buildFeeMetricCard(
          context,
          label: 'Min Booking',
          value: '${settings.minimumBookingHours} hrs',
          valueColor: colors.info,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Max Booking',
          value: '${settings.maxBookingDays} days',
          valueColor: colors.info,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Default Shift',
          value:
              '${settings.defaultStartHour}:00 - ${settings.defaultEndHour}:00',
          valueColor: colors.primary,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Pending Reminder',
          value: reminderHours == 0 ? 'Off' : '$reminderHours hrs before',
          valueColor: colors.warning,
        ),
      ],
    );
  }

  Widget _buildWithdrawalsSnapshot(BuildContext context) {
    final colors = context.colors;
    return _buildMetricsSnapshot(
      context,
      icon: Icons.account_balance_wallet_outlined,
      title: 'Withdrawals',
      description: 'Withdrawal amount limits and open requests.',
      section: SettingsSection.withdrawals,
      metrics: [
        _buildFeeMetricCard(
          context,
          label: 'Min Withdraw',
          value: settings.minWithdrawAmount.toUsdAmount,
          valueColor: colors.info,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Max Withdraw',
          value: settings.maxWithdrawAmount.toUsdAmount,
          valueColor: colors.primary,
        ),
        if (AppConstants.showMaxPendingWithdrawRequests)
          _buildFeeMetricCard(
            context,
            label: 'Open Requests',
            value: '${settings.maxPendingWithdrawRequests}',
            valueColor: colors.warning,
          ),
      ],
    );
  }

  Widget _buildDocumentsSnapshot(BuildContext context) {
    final colors = context.colors;
    return _buildMetricsSnapshot(
      context,
      icon: Icons.description_outlined,
      title: 'Documents',
      description: 'Document expiry reminders.',
      section: SettingsSection.documents,
      metrics: [
        _buildFeeMetricCard(
          context,
          label: 'Remind Before',
          value: '${settings.remindExpiryBefore} days',
          valueColor: colors.info,
        ),
        _buildFeeMetricCard(
          context,
          label: 'Buffer After',
          value: '${settings.extendedBufferDays} days',
          valueColor: colors.warning,
        ),
      ],
    );
  }

  /// A snapshot card: header with an Edit button that opens [section], then
  /// the [metrics] in a wrapping row.
  Widget _buildMetricsSnapshot(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    required SettingsSection section,
    required List<Widget> metrics,
  }) {
    final colors = context.colors;
    return QuickContainer(
      p: AppSpacing.xl,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight.withValues(alpha: 0.8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              QuickContainer(
                p: AppSpacing.sm,
                radius: AppRadius.md,
                color: colors.primary.withValues(alpha: 0.12),
                child: Icon(icon, size: AppSpacing.xl, color: colors.primary),
              ),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.textTheme.titleMedium?.semiBold(),
                    ),
                    AppSpacing.xs.h,
                    Text(
                      description,
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AppButton(
                text: 'Edit',
                fullWidth: false,
                type: ButtonType.secondaryOff,
                size: ButtonSize.small,
                leading: const Icon(Icons.edit_outlined, size: AppSpacing.md),
                onPressed: () => onNavigateToSection(section),
              ),
            ],
          ),
          AppSpacing.xl.h,
          LayoutBuilder(
            builder: (context, constraints) {
              // Two per row on narrow screens, all in one row otherwise.
              final perRow =
                  constraints.maxWidth < AppLayout.tableCardBreakpoint
                  ? 2
                  : (metrics.length > 4 ? 3 : metrics.length);
              final itemWidth =
                  (constraints.maxWidth - AppSpacing.md * (perRow - 1)) /
                  perRow;
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final metric in metrics)
                    SizedBox(width: itemWidth, child: metric),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFeeMetricCard(
    BuildContext context, {
    required String label,
    required String value,
    required Color valueColor,
  }) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.backgroundLight,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: colors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.textTheme.labelSmall?.colour(
              colors.onSurfaceSecondary,
            ),
          ),
          AppSpacing.xs.h,
          Text(
            value,
            style: context.textTheme.titleLarge?.bold().colour(valueColor),
          ),
        ],
      ),
    );
  }
}
