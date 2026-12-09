import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/misc/app_logo.dart';
import '../../di/location_share.providers.dart';
import '../controllers/location_share.controller.dart';

/// Public page a company sends to a guard without an account: the guard taps
/// Start and the browser location is shared with the booking until it ends.
///
/// Route: `/share-location/:token`
class LocationShareScreen extends ConsumerWidget {
  /// Prefix of the page, for the router's public-route check.
  static const pathPrefix = '/share-location';

  /// Route pattern of this screen.
  static const route = '$pathPrefix/:token';

  const LocationShareScreen({super.key, required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final provider = locationShareControllerProvider(token);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    return Scaffold(
      backgroundColor: colors.backgroundLight,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.xxl,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.xlRadius,
                border: Border.all(
                  color: colors.borderLight.withValues(alpha: 0.8),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(size: 64),
                  AppSpacing.lg.h,
                  _Body(state: state, controller: controller),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.controller});

  final LocationShareState state;
  final LocationShareController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final info = state.info;

    switch (state.phase) {
      case LocationSharePhase.loading:
        return const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: CircularProgressIndicator(),
        );

      case LocationSharePhase.invalid:
        return _Message(
          icon: Icons.link_off_rounded,
          title: l10n.shareLocationInvalidTitle,
          message: l10n.shareLocationInvalidMessage,
        );

      case LocationSharePhase.ended:
        return _Message(
          icon: Icons.check_circle_outline_rounded,
          title: l10n.shareLocationEndedTitle,
          message: l10n.shareLocationEndedMessage,
        );

      case LocationSharePhase.failed:
        return _Message(
          icon: Icons.wifi_off_rounded,
          title: l10n.shareLocationTitle,
          message: l10n.shareLocationLoadFailed,
          action: AppButton.fill(
            text: l10n.shareLocationRetry,
            size: ButtonSize.medium,
            fullWidth: true,
            onPressed: controller.load,
          ),
        );

      case LocationSharePhase.ready:
      case LocationSharePhase.requesting:
      case LocationSharePhase.permissionDenied:
      case LocationSharePhase.serviceDisabled:
        final company = info?.companyName?.trim() ?? '';
        final booking = info?.bookingNumber ?? '';
        final problem = switch (state.phase) {
          LocationSharePhase.permissionDenied =>
            l10n.shareLocationPermissionDenied,
          LocationSharePhase.serviceDisabled =>
            l10n.shareLocationServiceDisabled,
          _ => null,
        };
        return _Message(
          icon: Icons.share_location_rounded,
          title: l10n.shareLocationTitle,
          message: company.isEmpty
              ? l10n.shareLocationIntroNoCompany(booking)
              : l10n.shareLocationIntro(company, booking),
          detail: info?.guardName?.trim().isNotEmpty ?? false
              ? l10n.shareLocationGuardName(info!.guardName!)
              : null,
          problem: problem,
          action: AppButton.fill(
            text: state.phase == LocationSharePhase.requesting
                ? l10n.shareLocationRequesting
                : l10n.shareLocationStart,
            size: ButtonSize.medium,
            fullWidth: true,
            isLoading: state.phase == LocationSharePhase.requesting,
            onPressed: controller.start,
          ),
        );

      case LocationSharePhase.sharing:
        final sent = state.lastSentAt;
        return _Message(
          icon: Icons.my_location_rounded,
          title: l10n.shareLocationSharing,
          message: l10n.shareLocationKeepOpen,
          detail: sent == null
              ? l10n.shareLocationNotSentYet
              : l10n.shareLocationLastSent(sent.timeAgo),
          problem: state.sendFailing ? l10n.shareLocationSendFailing : null,
          action: AppButton.outline(
            text: l10n.shareLocationStop,
            type: ButtonType.secondaryOff,
            size: ButtonSize.medium,
            fullWidth: true,
            onPressed: controller.stop,
          ),
        );
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.detail,
    this.problem,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? detail;
  final String? problem;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: colors.primary),
        AppSpacing.md.h,
        Text(
          title,
          style: context.textTheme.titleLarge?.bold().colour(colors.onSurface),
          textAlign: TextAlign.center,
        ),
        AppSpacing.sm.h,
        Text(
          message,
          style: context.textTheme.bodyMedium?.colour(
            colors.onSurfaceSecondary,
          ),
          textAlign: TextAlign.center,
        ),
        if (detail != null) ...[
          AppSpacing.md.h,
          Text(
            detail!,
            style: context.textTheme.bodyMedium?.semiBold().colour(
              colors.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        if (problem != null) ...[
          AppSpacing.md.h,
          Text(
            problem!,
            style: context.textTheme.bodySmall?.colour(colors.error),
            textAlign: TextAlign.center,
          ),
        ],
        if (action != null) ...[AppSpacing.xl.h, action!],
      ],
    );
  }
}
