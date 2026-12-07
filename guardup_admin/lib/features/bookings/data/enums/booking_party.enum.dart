import 'package:flutter/material.dart';

import '/gen/app_localizations.dart';

/// A side of a booking a listing can be scoped to (opened from a user's
/// details). Each matches a different column of `public.bookings`.
enum BookingParty {
  /// `customer_id` = `users.id`.
  customer,

  /// `company_id` = `companies.id`.
  company,

  /// `bodyguard_ids` contains `bodyguards.id`.
  bodyguard;

  bool get isCustomer => this == BookingParty.customer;
  bool get isCompany => this == BookingParty.company;
  bool get isBodyguard => this == BookingParty.bodyguard;

  String label([AppLocalizations? l10n]) {
    switch (this) {
      case BookingParty.customer:
        return 'Customer';
      case BookingParty.company:
        return 'Company';
      case BookingParty.bodyguard:
        return 'Bodyguard';
    }
  }

  IconData get icon {
    switch (this) {
      case BookingParty.customer:
        return Icons.person_outline_rounded;
      case BookingParty.company:
        return Icons.business_outlined;
      case BookingParty.bodyguard:
        return Icons.shield_outlined;
    }
  }
}
