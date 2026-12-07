import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/api/json_keys.dart';
import 'package:guardup/features/promotions/data/enums/promotion_status.enum.dart';
import 'package:guardup/features/promotions/data/models/promotion.model.dart';
import 'package:guardup/features/promotions/data/models/promotion_request.model.dart';

void main() {
  const row = {
    'id': 'p1',
    'company_id': 'c1',
    'banner_url': 'https://example.com/a.png',
    'title': 'Ad',
    'start_date': '2026-12-07',
    'end_date': '2026-12-13',
    'amount': 499,
    'status': 'BLOCKED',
    'company': {'id': 'c1', 'company_name': 'Shield'},
  };

  test('parses a row with its company', () {
    final promotion = PromotionModel.fromJson(row);

    expect(promotion.status, PromotionStatus.blocked);
    expect(promotion.amount, 499.0);
    expect(promotion.company?.companyName, 'Shield');
  });

  test('an unknown status is never active', () {
    final promotion = PromotionModel.fromJson({...row, 'status': 'NEW'});

    expect(promotion.status, PromotionStatus.deactive);
  });

  test('an edit sends no company or start date and can clear the text', () {
    const request = PromotionRequest(
      title: ' Ad ',
      bannerUrl: 'url',
      description: '  ',
    );

    expect(request.toJson(), {
      JsonKeys.title: 'Ad',
      JsonKeys.bannerUrl: 'url',
      JsonKeys.description: null,
    });
  });
}
