import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/rating_and_reviews/bloc/review_form/review_form_bloc.dart';
import 'package:guardup/features/rating_and_reviews/data/models/review.model.dart';
import 'package:guardup/features/rating_and_reviews/data/models/review_request.model.dart';
import 'package:guardup/features/rating_and_reviews/data/repositories/review.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockReviewRepository extends Mock implements ReviewRepository {}

class _FakeReviewRequest extends Fake implements ReviewRequest {}

ReviewModel _review({int rating = 4}) => ReviewModel(
  id: 'rev_1',
  bookingId: 'bk_1',
  customerId: 'cust_1',
  customerName: 'Sam',
  bodyguardIds: const ['bg_1', 'bg_2'],
  rating: rating,
  reviewText: 'Great',
  createdAt: DateTime(2026, 12, 16),
);

void main() {
  late _MockReviewRepository repository;

  setUpAll(() => registerFallbackValue(_FakeReviewRequest()));
  setUp(() => repository = _MockReviewRepository());

  ReviewFormBloc build() =>
      ReviewFormBloc(repository, bookingId: 'bk_1', customerId: 'cust_1');

  group('ReviewFormBloc', () {
    blocTest<ReviewFormBloc, ReviewFormState>(
      'a star sets the rating and allows submitting',
      build: build,
      act: (bloc) => bloc.add(const ReviewRatingChanged(4)),
      expect: () => [const ReviewFormState(rating: 4)],
      verify: (bloc) => expect(bloc.state.canSubmit, isTrue),
    );

    blocTest<ReviewFormBloc, ReviewFormState>(
      'keeps the rating within 1 to 5',
      build: build,
      act: (bloc) => bloc
        ..add(const ReviewRatingChanged(9))
        ..add(const ReviewRatingChanged(0)),
      expect: () => [
        const ReviewFormState(rating: 5),
        const ReviewFormState(rating: 1),
      ],
    );

    blocTest<ReviewFormBloc, ReviewFormState>(
      'does not submit without a rating',
      build: build,
      act: (bloc) => bloc.add(const ReviewSubmitted(text: 'Great')),
      expect: () => <ReviewFormState>[],
      verify: (_) => verifyNever(() => repository.create(any())),
    );

    blocTest<ReviewFormBloc, ReviewFormState>(
      'submits the booking, customer, rating and text',
      build: () {
        when(() => repository.create(any())).thenAnswer((_) async => _review());
        return build();
      },
      seed: () => const ReviewFormState(rating: 4),
      act: (bloc) => bloc.add(const ReviewSubmitted(text: 'Great')),
      expect: () => [
        const ReviewFormState(rating: 4, submitStatus: ApiState.loading()),
        ReviewFormState(rating: 4, submitStatus: ApiState.success(_review())),
      ],
      verify: (_) => verify(
        () => repository.create(
          const ReviewRequest(
            bookingId: 'bk_1',
            customerId: 'cust_1',
            rating: 4,
            reviewText: 'Great',
          ),
        ),
      ).called(1),
    );

    blocTest<ReviewFormBloc, ReviewFormState>(
      'a failed submit keeps the rating so the customer can retry',
      build: () {
        when(
          () => repository.create(any()),
        ).thenThrow(ApiException('Only a completed booking can be reviewed'));
        return build();
      },
      seed: () => const ReviewFormState(rating: 5),
      act: (bloc) => bloc.add(const ReviewSubmitted()),
      verify: (bloc) {
        expect(bloc.state.rating, 5);
        expect(bloc.state.submitStatus.isFailure, isTrue);
        expect(
          bloc.state.submitStatus.errorMessageOrNull,
          'Only a completed booking can be reviewed',
        );
        expect(bloc.state.canSubmit, isTrue);
      },
    );
  });

  group('ReviewRequest', () {
    test('sends only the fields the customer chooses', () {
      expect(
        const ReviewRequest(
          bookingId: 'bk_1',
          customerId: 'cust_1',
          rating: 5,
          reviewText: '  Great  ',
        ).toJson(),
        {
          'booking_id': 'bk_1',
          'customer_id': 'cust_1',
          'rating': 5,
          'review_text': 'Great',
        },
      );
    });

    test('leaves out an empty text', () {
      final json = const ReviewRequest(
        bookingId: 'bk_1',
        customerId: 'cust_1',
        rating: 3,
        reviewText: '   ',
      ).toJson();
      expect(json.containsKey('review_text'), isFalse);
    });
  });

  group('ReviewModel', () {
    test('reads a reviews row', () {
      final review = ReviewModel.fromJson({
        'id': 'rev_1',
        'booking_id': 'bk_1',
        'customer_id': 'cust_1',
        'customer_name': 'Sam',
        'customer_image_url': null,
        'bodyguard_ids': ['bg_1', 'bg_2'],
        'company_id': null,
        'rating': 5,
        'review_text': null,
        'created_at': '2026-12-16T10:00:00+00:00',
        'updated_at': '2026-12-16T10:00:00+00:00',
      });
      expect(review.rating, 5);
      expect(review.bodyguardIds, ['bg_1', 'bg_2']);
      expect(review.reviewText, isNull);
    });
  });
}
