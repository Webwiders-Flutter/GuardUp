import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/json_converters.dart';

part 'membership_upgrade_quote.model.freezed.dart';
part 'membership_upgrade_quote.model.g.dart';

/// What upgrading the current membership to [planId] costs, as priced by
/// `get_membership_upgrade_quotes()`.
@freezed
abstract class MembershipUpgradeQuote with _$MembershipUpgradeQuote {
  const factory MembershipUpgradeQuote({
    /// The membership that would be replaced.
    required String membershipId,
    required String planId,

    /// What is paid now.
    @DoubleConverter() required double charge,

    /// Unused days of the current plan taken off the price.
    @DoubleConverter() @Default(0.0) double credit,

    /// Days left of the current plan that are credited; `0` means the month
    /// restarts today.
    @Default(0) int remainingDays,
    required DateTime newStart,
    required DateTime newEnd,
  }) = _MembershipUpgradeQuote;

  factory MembershipUpgradeQuote.fromJson(Map<String, dynamic> json) =>
      _$MembershipUpgradeQuoteFromJson(json);
}
