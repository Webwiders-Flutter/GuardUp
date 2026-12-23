import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/state/app_state_view.dart';

/// Empty chat: a short introduction and example questions to start from.
class ChatWelcome extends StatelessWidget {
  const ChatWelcome({super.key, required this.onSuggestionSelected});

  final ValueChanged<String> onSuggestionSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final suggestions = [
      l10n.askGuardUpSuggestionAttention,
      l10n.askGuardUpSuggestionPending,
      l10n.askGuardUpSuggestionEarnings,
      l10n.askGuardUpSuggestionWithdrawals,
      l10n.askGuardUpSuggestionReports,
      l10n.askGuardUpSuggestionOverview,
      l10n.askGuardUpSuggestionCommission,
    ];

    return Column(
      children: [
        Expanded(
          child: AppStateView.empty(
            icon: Icons.auto_awesome_outlined,
            message: l10n.askGuardUpWelcomeTitle,
            subtitle: l10n.askGuardUpWelcomeSubtitle,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final suggestion in suggestions)
              AppChip(
                color: context.colors.primary,
                title: suggestion,
                size: AppChipSize.large,
                onTap: () => onSuggestionSelected(suggestion),
              ),
          ],
        ),
      ],
    );
  }
}
