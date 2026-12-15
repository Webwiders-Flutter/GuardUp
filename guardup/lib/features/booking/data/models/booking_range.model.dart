import 'package:equatable/equatable.dart';

/// What a customer books: one continuous stretch from [start] to [end], in the
/// booking location's wall clock time. Every day in between is booked; what is
/// paid per guard depends on their weekly availability (see `BookingHours`).
class BookingRange extends Equatable {
  const BookingRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  /// Calendar days touched, counting the first and the last.
  int get dayCount =>
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;

  @override
  List<Object?> get props => [start, end];
}
