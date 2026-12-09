import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/di/injection_container.dart';
import '/core/extensions/localization.extension.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/location_sharing_resume/location_sharing_resume_cubit.dart';

/// Guard-side: when the app opens and a booking is still sharing the live
/// location, resumes tracking, or asks the guard to turn location access back
/// on. Refusing (or not completing it in the settings) stops the sharing.
class LocationSharingResumeScope extends StatelessWidget {
  const LocationSharingResumeScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<LocationSharingResumeCubit>()..check(),
      child: _ResumeListener(child: child),
    );
  }
}

class _ResumeListener extends StatefulWidget {
  const _ResumeListener({required this.child});

  final Widget child;

  @override
  State<_ResumeListener> createState() => _ResumeListenerState();
}

class _ResumeListenerState extends State<_ResumeListener>
    with WidgetsBindingObserver {
  bool _awaitingSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingSettings) {
      _awaitingSettings = false;
      context.read<LocationSharingResumeCubit>().recheck();
    }
  }

  Future<void> _onState(BuildContext context, LocationResumeState state) async {
    final cubit = context.read<LocationSharingResumeCubit>();
    switch (state.phase) {
      case LocationResumePhase.accessNeeded:
        final result = await AppPopup.show(
          context: context,
          title: context.l10n.locationSharingResumeTitle,
          message: context.l10n.locationSharingResumeMessage,
          icon: Icons.share_location_rounded,
          variant: PopupVariant.warning,
          barrierDismissible: false,
          showCloseButton: false,
        );
        if (result?.action == PopupAction.confirm) {
          await cubit.allow();
        } else {
          await cubit.stopSharing();
        }
      case LocationResumePhase.settingsNeeded:
        _awaitingSettings = true;
        await cubit.openSettings();
      case LocationResumePhase.stopped:
        if (context.mounted) {
          AppSnackbar.info(context.l10n.locationSharingStoppedMessage);
        }
      case LocationResumePhase.idle:
      case LocationResumePhase.active:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LocationSharingResumeCubit, LocationResumeState>(
      listener: _onState,
      child: widget.child,
    );
  }
}
