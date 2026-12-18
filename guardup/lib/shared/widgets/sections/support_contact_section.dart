import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/features/legal/presentation/screens/contact_us.screen.dart';
import '/features/settings/settings.dart';

/// "Need assistance?" block for the gate screens (maintenance, forced update):
/// one row of equal tiles, Contact Us (the in-app form, pre-filled with
/// [contactArgs]) first and, when [settings] are loaded, WhatsApp, Call and
/// Email from the support contacts.
///
/// The gate screens sit above the router, so the form is pushed on the
/// gate's own [Navigator] instead of a router route.
class SupportContactSection extends StatelessWidget {
  const SupportContactSection({
    super.key,
    required this.settings,
    required this.contactArgs,
    required this.whatsAppMessage,
    required this.emailSubject,
    this.emailBody,
  });

  final AdminSettingsModel? settings;
  final ContactUsArgs contactArgs;
  final String whatsAppMessage;
  final String emailSubject;
  final String? emailBody;

  void _openContactForm(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ContactUsScreen(args: contactArgs, onClose: navigator.pop),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = this.settings;
    final hours = settings?.supportHours;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(color: context.colors.borderColor.withValues(alpha: 0.4)),
        AppSpacing.md.h,
        Text(
          l10n.needUrgentAssistance,
          style: context.textTheme.bodySmall?.semiBold().colour(
            context.colors.onSurfaceVariant,
          ),
        ),
        if (hours != null && hours.isNotEmpty) ...[
          (AppSpacing.xs / 2).h,
          Text(
            hours,
            style: context.textTheme.labelSmall?.colour(
              context.colors.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ],
        AppSpacing.md.h,
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.xxxl * 13),
          child: Row(
            children: [
              Expanded(
                child: _SupportTile(
                  icon: Icons.support_agent_rounded,
                  label: l10n.contactUs,
                  highlighted: true,
                  onTap: () => _openContactForm(context),
                ),
              ),
              if (settings != null) ...[
                AppSpacing.sm.w,
                Expanded(
                  child: _SupportTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: l10n.whatsApp,
                    onTap: () => AppLauncher.openWhatsApp(
                      phone: settings.supportWhatsappPhoneNumber,
                      message: whatsAppMessage,
                    ),
                  ),
                ),
                AppSpacing.sm.w,
                Expanded(
                  child: _SupportTile(
                    icon: Icons.phone_outlined,
                    label: l10n.callAction,
                    onTap: () =>
                        AppLauncher.callPhone(settings.supportCallPhoneNumber),
                  ),
                ),
                AppSpacing.sm.w,
                Expanded(
                  child: _SupportTile(
                    icon: Icons.mail_outline_rounded,
                    label: l10n.email,
                    onTap: () => AppLauncher.sendEmail(
                      email: settings.supportEmail,
                      subject: emailSubject,
                      body: emailBody,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One support option: icon over a short label, in an outlined tile.
class _SupportTile extends StatelessWidget {
  const _SupportTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = highlighted ? colors.primary : colors.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.md.toBorderRadius,
      child: QuickContainer(
        py: AppSpacing.md,
        radius: AppRadius.md,
        color: highlighted
            ? colors.primary.withValues(alpha: 0.1)
            : colors.surface,
        border: Border.all(
          color: highlighted
              ? colors.primary.withValues(alpha: 0.4)
              : colors.borderColor.withValues(alpha: 0.6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSizes.iconMd, color: tone),
            AppSpacing.xs.h,
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.semiBold().colour(tone),
            ),
          ],
        ),
      ),
    );
  }
}
