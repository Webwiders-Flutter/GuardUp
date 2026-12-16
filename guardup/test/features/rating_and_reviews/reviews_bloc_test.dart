import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/company/data/models/company.model.dart';
import 'package:guardup/features/rating_and_reviews/bloc/reviews/reviews_bloc.dart';
import 'package:guardup/shared/bloc/pagination/pagination.dart';
import 'package:guardup/features/rating_and_reviews/data/models/review.model.dart';
import 'package:guardup/features/rating_and_reviews/data/models/review_filters.model.dart';
import 'package:guardup/features/rating_and_reviews/data/repositories/review.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockReviewRepository extends Mock implements ReviewRepository {}

ReviewModel _review(String id) => ReviewModel(
  id: id,
  bookingId: 'bk_$id',
  customerId: 'cust',
  customerName: 'Sam',
  bodyguardIds: const ['bg_1'],
  rating: 5,
  createdAt: DateTime(2026, 12, 16),
);

void main() {
  group('ReviewsBloc', () {
    late _MockReviewRepository repository;
    const filters = ReviewFilters(bodyguardId: 'bg_1');

    setUpAll(() => registerFallbackValue(const ReviewFilters()));
    setUp(() => repository = _MockReviewRepository());

    blocTest<ReviewsBloc, ReviewsState>(
      'loads the first page of the guard\'s reviews through the repository',
      build: () {
        when(
          () => repository.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: [_review('1')], total: 1));
        return ReviewsBloc(repository, initialFilters: filters, pageSize: 10);
      },
      act: (bloc) => bloc.add(const PaginationLoadRequested()),
      verify: (bloc) {
        expect(bloc.state.pagination.items, [_review('1')]);
        expect(bloc.state.pagination.total, 1);
        verify(
          () => repository.getPaginated(
            page: 1,
            pageSize: 10,
            filters: filters,
            search: null,
          ),
        ).called(1);
      },
    );

    blocTest<ReviewsBloc, ReviewsState>(
      'asks for the next page and appends it',
      build: () {
        when(
          () => repository.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((invocation) async {
          final page = invocation.namedArguments[#page] as int;
          return (data: [_review('p$page')], total: 2);
        });
        return ReviewsBloc(repository, initialFilters: filters, pageSize: 1);
      },
      act: (bloc) async {
        bloc.add(const PaginationLoadRequested());
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        bloc.add(const PaginationNextPageRequested());
      },
      verify: (bloc) =>
          expect(bloc.state.pagination.items.map((r) => r.id), ['p1', 'p2']),
    );
  });

  group('review_count on profiles', () {
    test('a bodyguard row carries rating and review_count', () {
      final guard = BodyGuardModel.fromJson({
        'id': 'bg_1',
        'rating': 4.5,
        'review_count': 12,
      });
      expect(guard.rating, 4.5);
      expect(guard.reviewCount, 12);
    });

    test('a company row carries rating and review_count', () {
      final company = CompanyModel.fromJson({
        'id': 'co_1',
        'rating': 3.0,
        'review_count': 7,
      });
      expect(company.rating, 3.0);
      expect(company.reviewCount, 7);
    });

    test('a profile with no reviews reads as 0 / 0', () {
      final guard = BodyGuardModel.fromJson({'id': 'bg_1'});
      expect(guard.rating, 0);
      expect(guard.reviewCount, 0);
    });

    test('review_count is never written back', () {
      final json = const BodyGuardModel(id: 'bg_1', reviewCount: 3).toJson();
      expect(json.containsKey('review_count'), isFalse);
    });
  });
}
