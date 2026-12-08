import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/user_report.extension.dart';
import '/core/state/api_state.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/selection/app_selectable_chip.dart';
import '/shared/widgets/selection/selection.controller.dart';
import '../../bloc/report_user/report_user_cubit.dart';
import '../../data/enums/user_report_reason.enum.dart';
import '../../data/models/create_user_report_request.model.dart';

/// Bottom sheet to report the other party of a booking.
class ReportUserSheet extends StatefulWidget {
  const ReportUserSheet({
    super.key,
    required this.reporterId,
    required this.reportedUserId,
    required this.bookingId,
  });

  final String reporterId;
  final String reportedUserId;
  final String bookingId;

  static Future<void> show(
    BuildContext context, {
    required String reporterId,
    required String reportedUserId,
    required String reportedName,
    required String bookingId,
  }) {
    return AppSheet.show<void>(
      context: context,
      title: context.l10n.reportUserTitle(reportedName),
      subtitle: context.l10n.reportUserSubtitle,
      child: BlocProvider(
        create: (_) => sl<ReportUserCubit>(),
        child: ReportUserSheet(
          reporterId: reporterId,
          reportedUserId: reportedUserId,
          bookingId: bookingId,
        ),
      ),
    );
  }

  @override
  State<ReportUserSheet> createState() => _ReportUserSheetState();
}

class _ReportUserSheetState extends State<ReportUserSheet> {
  final _reason = SelectionController<UserReportReason>.single();
  final _details = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    _details.dispose();
    super.dispose();
  }

  void _submit(UserReportReason reason) {
    context.read<ReportUserCubit>().submit(
      CreateUserReportRequest(
        reporterId: widget.reporterId,
        reportedUserId: widget.reportedUserId,
        bookingId: widget.bookingId,
        reason: reason,
        description: _details.text,
      ),
    );
  }

  void _onState(BuildContext context, ApiState<void> state) {
    if (state.isSuccess) {
      AppSnackbar.success(context.l10n.reportSubmitted);
      context.pop();
      return;
    }
    final error = state.errorOrNull;
    AppSnackbar.error(
      error is ApiException && error.type == ApiErrorType.conflict
          ? context.l10n.reportAlreadySubmitted
          : context.apiErrorText(error),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReportUserCubit, ApiState<void>>(
      listenWhen: (_, state) => state.isSuccess || state.isFailure,
      listener: _onState,
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final reason in UserReportReason.values) ...[
            AppSelectableChip<UserReportReason>(
              controller: _reason,
              value: reason,
              label: reason.label(context),
              enabled: !state.isLoading,
            ),
            AppSpacing.sm.h,
          ],
          AppSpacing.sm.h,
          AppTextField.multiline(
            controller: _details,
            maxLength: 1000,
            enabled: !state.isLoading,
            decoration: InputDecoration(
              hintText: context.l10n.reportDetailsHint,
            ),
          ),
          AppSpacing.lg.h,
          ValueListenableBuilder(
            valueListenable: _reason,
            builder: (context, _, _) {
              final reason = _reason.selectedItem;
              return AppButton(
                text: context.l10n.submitReport,
                isLoading: state.isLoading,
                onPressed: reason == null ? null : () => _submit(reason),
              );
            },
          ),
        ],
      ),
    );
  }
}
