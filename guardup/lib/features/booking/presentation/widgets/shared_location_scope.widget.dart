import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/di/injection_container.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/booking.extension.dart';
import '/core/state/api_state.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/shared_location/shared_location_cubit.dart';
import '../../data/models/booking.model.dart';
import 'booking_action_helper.dart';

/// Provides a [SharedLocationCubit] to [child] and reacts to its results:
/// a success snackbar and [onChanged] (reload the booking or list), or the
/// error (location access problems offer the settings that fix them).
///
/// Wrap any screen whose [BookingActionHelper] location actions
/// (`trackLocation`, `approveLocation`, `rejectLocation`, `pauseLocation`)
/// are used.
class SharedLocationScope extends StatelessWidget {
  const SharedLocationScope({
    super.key,
    required this.onChanged,
    required this.child,
  });

  /// Called after a location status change was saved.
  final VoidCallback onChanged;
  final Widget child;

  static bool _needsLocationAccess(ApiException error) =>
      error.type == ApiErrorType.serviceDisabled ||
      error.type == ApiErrorType.permissionDenied ||
      error.type == ApiErrorType.permissionDeniedForever;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<SharedLocationCubit>(),
      child: BlocListener<SharedLocationCubit, ApiState<BookingModel>>(
        listener: (context, state) {
          if (state.isSuccess) {
            final updated = state.dataOrNull;
            if (updated != null) {
              BookingActionHelper.showSharedLocationSuccessSnackbar(
                context,
                updated.sharedLocationStatus,
              );
            }
            onChanged();
          } else if (state.isFailure) {
            final error = state.errorOrNull;
            if (error is ApiException && _needsLocationAccess(error)) {
              BookingActionHelper.showLocationAccessNeeded(context, error);
              return;
            }
            AppSnackbar.error(
              context.apiErrorText(error, fallback: state.errorMessageOrNull),
            );
          }
        },
        child: child,
      ),
    );
  }
}
