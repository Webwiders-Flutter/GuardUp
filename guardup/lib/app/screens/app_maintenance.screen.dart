import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/settings/settings.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/features/legal/presentation/screens/contact_us.screen.dart';
import '/shared/widgets/sections/support_contact_section.dart';

/// Full-screen view shown when the platform is marked as under maintenance.
class AppMaintenanceScreen extends StatelessWidget {
  final AdminSettingsModel? settings;
  final bool isChecking;
  final VoidCallback? onCheckAgain;

  const AppMaintenanceScreen({
    super.key,
    this.settings,
    this.isChecking = false,
    this.onCheckAgain,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = settings?.maintenanceTitle?.isNotEmpty == true
        ? settings!.maintenanceTitle!
        : l10n.maintenanceTitle;
    final message = settings?.maintenanceMessage?.isNotEmpty == true
        ? settings!.maintenanceMessage!
        : l10n.maintenanceMessage;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: AppSpacing.xl.allPadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Maintenance Icon Badge
                  QuickContainer(
                    w: AppSpacing.xxxl * 3,
                    h: AppSpacing.xxxl * 3,
                    radius: AppRadius.full,
                    color: context.colors.warning.withValues(alpha: 0.12),
                    border: Border.all(
                      color: context.colors.warning.withValues(alpha: 0.3),
                      width: AppSpacing.xs / 2,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.engineering_rounded,
                      size: AppSpacing.xxxl + AppSpacing.lg,
                      color: context.colors.warning,
                    ),
                  ),
                  AppSpacing.xl.h,

                  // Status Badge
                  QuickContainer(
                    px: AppSpacing.md,
                    py: AppSpacing.xs,
                    radius: AppRadius.full,
                    color: context.colors.warning.withValues(alpha: 0.15),
                    child: Text(
                      l10n.maintenanceInProgress,
                      style: context.textTheme.labelSmall?.bold().colour(
                        context.colors.warning,
                      ),
                    ),
                  ),
                  AppSpacing.md.h,

                  // Title
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.textTheme.headlineSmall?.bold().colour(
                      context.colors.onSurface,
                    ),
                  ),
                  AppSpacing.sm.h,

                  // Message
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: (AppSpacing.xxxl * 13) + 4,
                    ),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodyMedium?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AppSpacing.xxl.h,

                  // Check Again Button
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSpacing.xxxl * 10,
                    ),
                    child: AppButton(
                      text: l10n.checkAgain,
                      leading: const Icon(Icons.refresh_rounded),
                      isLoading: isChecking,
                      onPressed: onCheckAgain,
                    ),
                  ),
                  AppSpacing.xxl.h,

                  // Support Section
                  SupportContactSection(
                    settings: settings,
                    contactArgs: ContactUsArgs(
                      subject: l10n.contactSubjectMaintenance,
                      message: l10n.contactMessageMaintenance,
                    ),
                    whatsAppMessage: l10n.maintenanceWhatsAppMessage,
                    emailSubject: l10n.maintenanceEmailSubject,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
