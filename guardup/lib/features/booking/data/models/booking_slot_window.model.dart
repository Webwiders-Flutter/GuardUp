import 'package:equatable/equatable.dart';

import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';

/// A scheduled date/time window sent to `bodyguards_available_for_slots`.
class BookingSlotWindow extends Equatable {
  const BookingSlotWindow({
    required this.date,
    required this.startTime,
    required this.endTime,
  });

  final DateTime date;
  final String startTime;
  final String endTime;

  Map<String, dynamic> toJson() => <String, dynamic>{
    JsonKeys.date: date.yyyyMMdd,
    JsonKeys.startTime: startTime,
    JsonKeys.endTime: endTime,
  };

  @override
  List<Object?> get props => [date.yyyyMMdd, startTime, endTime];
}
