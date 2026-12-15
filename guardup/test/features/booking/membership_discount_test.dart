import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/user_membership.extension.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/booking/data/models/booking_period.model.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';
import 'package:guardup/features/payments/data/models/membership_plan.model.dart';
import 'package:guardup/features/payments/data/models/user_membership.model.dart';

UserMembershipModel _membership(Map<String, dynamic> plan) =>
    UserMembershipModel(
      id: 'm',
      userId: 'u',
      planId: 'p',
      amount: 499,
      startDate: DateTime.utc(2026, 12, 1),
      endDate: DateTime.utc(2027, 1, 1),
      planSnapshot: MembershipPlanModel.fromJson({
        'id': 'p',
        'name': 'Gold',
        'price_per_month': 999,
        ...plan,
      }),
    );

void main() {
  group('UserMembershipX.discountFor', () {
    test('takes a percentage, up to the cap', () {
      final m = _membership({
        'discount': 20,
        'discount_type': 'PERCENTAGE',
        'discount_upto': 500,
      });

      expect(m.discountFor(1000), 200);
      expect(m.discountFor(5000), 500);
    });

    test('takes a flat amount, never more than the subtotal', () {
      final m = _membership({'discount': 200, 'discount_type': 'FLAT'});

      expect(m.discountFor(1000), 200);
      expect(m.discountFor(150), 150);
    });

    test('is 0 without a membership or a readable snapshot', () {
      const UserMembershipModel? none = null;
      expect(none.discountFor(1000), 0);

      final noSnapshot = UserMembershipModel(
        id: 'm',
        userId: 'u',
        amount: 0,
        startDate: DateTime.utc(2026, 12, 1),
        endDate: DateTime.utc(2027, 1, 1),
      );
      expect(noSnapshot.discountFor(1000), 0);
    });
  });

  group('booking with a membership discount', () {
    test('the platform absorbs it: commission and payout use the subtotal', () {
      final period = BookingPeriod(
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 14),
        startHour: 9,
        endHour: 19,
      );
      const guards = [BodyGuardModel(id: 'a', hourlyRate: 10)];
      final subtotal = 10.0 * period.totalHours;
      final m = _membership({'discount': 20, 'discount_type': 'PERCENTAGE'});

      final request = buildCreateBookingRequest(
        customerId: 'c',
        bodyguards: guards,
        period: period,
        discountAmount: m.discountFor(subtotal),
        taxPercent: 10,
        platformCommissionPercent: 10,
      );

      expect(request.subtotalAmount, subtotal);
      expect(request.discountAmount, closeTo(subtotal * 0.2, 0.001));
      expect(request.totalAmount, closeTo(subtotal * 0.8 * 1.1, 0.001));
      expect(request.platformCommissionAmount, closeTo(subtotal * 0.1, 0.001));
    });
  });
}
