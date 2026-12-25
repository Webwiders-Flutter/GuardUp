import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/app_constants.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/promotions/bloc/featured_promotions/featured_promotions_bloc.dart';
import 'package:guardup/features/promotions/data/models/promotion.model.dart';
import 'package:guardup/features/promotions/data/repositories/promotion.repository.dart';
import 'package:mocktail/mocktail.dart';

class MockPromotionRepository extends Mock implements PromotionRepository {}

PromotionModel _promotion(String id) => PromotionModel(
  id: id,
  companyId: 'company-$id',
  bannerUrl: 'https://example.com/$id.png',
  title: 'Ad $id',
  startDate: DateTime(2026, 12, 7),
  endDate: DateTime(2026, 12, 13),
);

void main() {
  group('FeaturedPromotionsBloc', () {
    late MockPromotionRepository repository;

    setUp(() => repository = MockPromotionRepository());

    blocTest<FeaturedPromotionsBloc, FeaturedPromotionsState>(
      'asks for the featured limit and shows the ads',
      build: () {
        when(() => repository.getRandomLive(limit: any(named: 'limit')))
            .thenAnswer((_) async => [_promotion('1')]);
        return FeaturedPromotionsBloc(repository, getShowAds: () => true);
      },
      act: (bloc) => bloc.add(const FeaturedPromotionsRequested()),
      verify: (bloc) {
        expect(bloc.state.promotions, [_promotion('1')]);
        verify(
          () => repository.getRandomLive(
            limit: AppConstants.featuredPromotionsLimit,
          ),
        ).called(1);
      },
    );

    blocTest<FeaturedPromotionsBloc, FeaturedPromotionsState>(
      'keeps the current ads when a refresh fails',
      build: () {
        var calls = 0;
        when(() => repository.getRandomLive(limit: any(named: 'limit')))
            .thenAnswer((_) async {
              if (calls++ == 0) return [_promotion('1')];
              throw ApiException('offline');
            });
        return FeaturedPromotionsBloc(repository, getShowAds: () => true);
      },
      act: (bloc) async {
        bloc.add(const FeaturedPromotionsRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const FeaturedPromotionsRequested());
      },
      verify: (bloc) {
        expect(bloc.state.status.isFailure, isTrue);
        expect(bloc.state.promotions, [_promotion('1')]);
      },
    );

    var showAds = false;
    final changes = StreamController<bool>.broadcast();
    tearDownAll(changes.close);

    blocTest<FeaturedPromotionsBloc, FeaturedPromotionsState>(
      'loads nothing while ads are hidden, and follows the setting',
      build: () {
        showAds = false;
        when(() => repository.getRandomLive(limit: any(named: 'limit')))
            .thenAnswer((_) async => [_promotion('1')]);
        return FeaturedPromotionsBloc(
          repository,
          getShowAds: () => showAds,
          showAdsChanges: changes.stream,
        );
      },
      act: (bloc) async {
        bloc.add(const FeaturedPromotionsRequested());
        await Future<void>.delayed(Duration.zero);
        verifyNever(() => repository.getRandomLive(limit: any(named: 'limit')));
        expect(bloc.state.isFirstLoad, isFalse);
        expect(bloc.state.promotions, isEmpty);

        showAds = true;
        changes.add(true);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(bloc.state.promotions, [_promotion('1')]);

        showAds = false;
        changes.add(false);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      },
      verify: (bloc) => expect(bloc.state.promotions, isEmpty),
    );
  });
}
