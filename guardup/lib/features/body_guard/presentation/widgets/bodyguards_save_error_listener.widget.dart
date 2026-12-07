import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/extensions/api_error.extension.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/bodyguards/bodyguards_bloc.dart';

/// Shows an error snackbar when a heart toggle ([BodyguardSaveToggled]) in the
/// nearest [BodyguardsBloc] fails. The bloc already reverted the heart.
///
/// Usable on its own (`child:`) or inside a `MultiBlocListener`.
class BodyguardsSaveErrorListener
    extends BlocListener<BodyguardsBloc, BodyguardsState> {
  BodyguardsSaveErrorListener({super.key, super.child})
    : super(
        listenWhen: (previous, current) =>
            previous.actionStatus != current.actionStatus,
        listener: (context, state) {
          final status = state.actionStatus;
          if (!status.isFailure) return;
          AppSnackbar.error(
            context.apiErrorText(
              status.errorOrNull,
              fallback: status.errorMessageOrNull,
            ),
          );
        },
      );
}
