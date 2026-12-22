import 'package:flutter/foundation.dart';

import '../enums/withdrawal_status.enum.dart';

/// Key of one withdrawals listing: a status tab (null = all statuses).
typedef WithdrawalListKey = ({WithdrawalStatus? status});

/// Everything [WithdrawalRepository.getPaginated] filters on.
@immutable
class WithdrawalFilters {
  const WithdrawalFilters({this.status, this.search});

  final WithdrawalStatus? status;

  /// Matched against the request number, the user's name, email and phone.
  final String? search;
}
