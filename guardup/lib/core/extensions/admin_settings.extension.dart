import 'package:flutter/widgets.dart';

import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/features/settings/settings.dart';
import '/gen/app_localizations.dart';

/// Hourly rate limits set by the admin. A limit of `0` is not applied.
extension AdminSettingsModelX on AdminSettingsModel {
  /// The allowed range in words, or `null` when there is no limit.
  String? hourlyRateLimitText(AppLocalizations l10n) {
    final min = minimumHourlyRate;
    final max = maximumHourlyRate;
    if (min > 0 && max > 0) {
      return l10n.hourlyRateBetween(min.toUsd, max.toUsd);
    }
    if (min > 0) return l10n.hourlyRateAtLeast(min.toUsd);
    if (max > 0) return l10n.hourlyRateAtMost(max.toUsd);
    return null;
  }

  /// Form validator for a bodyguard's hourly rate.
  String? validateHourlyRate(BuildContext context, String? value) {
    final rate = double.tryParse(value?.trim() ?? '');
    if (rate == null || rate <= 0) {
      return context.l10n.hourlyRateGreaterThanZero;
    }

    final isTooLow = minimumHourlyRate > 0 && rate < minimumHourlyRate;
    final isTooHigh = maximumHourlyRate > 0 && rate > maximumHourlyRate;
    return isTooLow || isTooHigh ? hourlyRateLimitText(context.l10n) : null;
  }
}
