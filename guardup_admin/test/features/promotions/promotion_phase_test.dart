import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/core/extensions/promotion.extension.dart';
import 'package:guardup_admin/features/promotions/data/enums/promotion_phase.enum.dart';
import 'package:guardup_admin/features/promotions/data/models/promotion.model.dart';

PromotionModel _ad(String status) => PromotionModel.fromJson({
  'id': 'p1',
  'company_id': 'c1',
  'banner_url': 'url',
  'title': 'Ad',
  'start_date': '2026-12-07',
  'end_date': '2026-12-13',
  'amount': 50,
  'status': status,
  'company': {'id': 'c1', 'user_id': 'u1', 'company_name': 'Shield'},
});

void main() {
  test('parses a row with its company', () {
    final ad = _ad('ACTIVE');

    expect(ad.companyDisplayName, 'Shield');
    expect(ad.durationDays, 7);
  });

  test('the phase follows status and inclusive run dates', () {
    final before = DateTime(2026, 12, 6);
    final lastDay = DateTime(2026, 12, 13, 23);
    final after = DateTime(2026, 12, 14);

    expect(_ad('ACTIVE').phaseOn(before), PromotionPhase.scheduled);
    expect(_ad('ACTIVE').phaseOn(lastDay), PromotionPhase.live);
    expect(_ad('DEACTIVE').phaseOn(lastDay), PromotionPhase.off);
    expect(_ad('ACTIVE').phaseOn(after), PromotionPhase.expired);
    expect(_ad('BLOCKED').phaseOn(after), PromotionPhase.suspended);
  });
}
