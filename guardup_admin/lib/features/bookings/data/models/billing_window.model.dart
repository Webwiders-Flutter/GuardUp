import 'package:freezed_annotation/freezed_annotation.dart';

part 'billing_window.model.freezed.dart';
part 'billing_window.model.g.dart';

/// Part of one working window of a guard that falls inside a booking and is
/// charged, in the booking location's wall clock time. Stored in
/// `booking_slots.billing_windows`.
@freezed
abstract class BillingWindow with _$BillingWindow {
  const factory BillingWindow({
    required DateTime start,
    required DateTime end,
    required int minutes,
  }) = _BillingWindow;

  factory BillingWindow.fromJson(Map<String, dynamic> json) =>
      _$BillingWindowFromJson(json);
}

/// What a guard is charged for, from their [BillingWindow]s.
extension BillingWindowsX on Iterable<BillingWindow> {
  int get minutes => fold(0, (sum, window) => sum + window.minutes);

  /// Billed hours: the worked time rounded up to a whole hour.
  int get billedHours => (minutes + 59) ~/ 60;

  /// Whether the billed hours are more than the worked time.
  bool get isRounded => minutes % 60 != 0;
}
