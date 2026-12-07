import 'package:flutter/material.dart';

import '/core/extensions/datetime.extension.dart';
import '/core/extensions/string.extension.dart';
import '/features/bookings/data/models/booking.model.dart';
import '/features/bookings/data/models/booking_slot.model.dart';

/// Display helpers for [BookingModel].
extension BookingDisplay on BookingModel {
  /// Booked through a company (`company_id` set).
  bool get hasCompany => companyId?.isNotBlank ?? false;

  String get customerDisplayName {
    final name = customer?.name.trim() ?? '';
    if (name.isNotEmpty) return name;
    return customer?.email ?? 'Unknown customer';
  }

  /// The company name, or "Independent" for a booking without a company.
  String get companyDisplayName {
    final name = company?.companyName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return hasCompany ? 'Unknown company' : 'Independent';
  }

  /// "1 Guard", "3 Guards".
  String get guardsLabel {
    final count = bodyguardIds.length;
    return '$count Guard${count == 1 ? '' : 's'}';
  }
}

/// Display helpers for [BookingSlotModel].
extension BookingSlotDisplay on BookingSlotModel {
  /// "Dec 1, 2026" or "Dec 1, 2026 to Dec 2, 2026".
  String get dateRangeLabel => DateUtils.isSameDay(startDate, endDate)
      ? startDate.postDate
      : '${startDate.postDate} to ${endDate.postDate}';

  /// "9:00 AM - 5:00 PM".
  String get timeRangeLabel => '${startTime.time12h} - ${endTime.time12h}';
}
