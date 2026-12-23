import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/misc/app_logo.dart';
import '../../data/enums/location_view_link_state.enum.dart';
import '../../di/location_view.providers.dart';
import '../widgets/location_view_map.widget.dart';

/// Public page a customer sends to family: the live location of the booking's
/// guards, without an account, until the booking ends or the link is stopped.
///
/// Route: `/track/:token`
class LocationViewScreen extends ConsumerWidget {
  /// Prefix of the page, for the router's public-route check.
  static const pathPrefix = '/track/';

  /// Route pattern of this screen.
  static const route = '$pathPrefix:token';

  const LocationViewScreen({super.key, required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = locationViewControllerProvider(token);
    final state = ref.watch(provider);

    final Widget body = switch (state.info?.state) {
      null when !state.failed => const Center(
        child: CircularProgressIndicator(),
      ),
      null => _Message(
        icon: Icons.wifi_off_rounded,
        title: l10n.locationViewTitle,
        message: l10n.locationViewLoadFailed,
        action: AppButton.fill(
          text: l10n.shareLocationRetry,
          size: ButtonSize.medium,
          fullWidth: true,
          onPressed: ref.read(provider.notifier).retry,
        ),
      ),
      LocationViewLinkState.active => LocationViewMap(
        guards: state.info!.guards,
        offline: state.failed,
      ),
      LocationViewLinkState.paused => _Message(
        icon: Icons.pause_circle_outline_rounded,
        title: l10n.locationViewPausedTitle,
        message: l10n.locationViewPausedMessage,
      ),
      LocationViewLinkState.ended => _Message(
        icon: Icons.check_circle_outline_rounded,
        title: l10n.locationViewEndedTitle,
        message: l10n.locationViewEndedMessage,
      ),
      LocationViewLinkState.invalid => _Message(
        icon: Icons.link_off_rounded,
        title: l10n.locationViewInvalidTitle,
        message: l10n.locationViewInvalidMessage,
      ),
    };

    return Scaffold(
      backgroundColor: context.colors.backgroundLight,
      body: body,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.xl.allPadding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: QuickContainer(
            w: double.infinity,
            p: AppSpacing.xxl,
            radius: AppRadius.xl,
            color: colors.surface,
            borderColor: colors.borderLight,
            borderWidth: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 64),
                AppSpacing.lg.h,
                Icon(icon, size: 40, color: colors.primary),
                AppSpacing.md.h,
                Text(
                  title,
                  style: context.textTheme.titleLarge?.bold().colour(
                    colors.onSurface,
                  ),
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
                if (action != null) ...[AppSpacing.xl.h, action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
