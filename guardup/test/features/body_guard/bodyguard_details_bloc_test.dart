import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/body_guard/bloc/bodyguard_details/bodyguard_details_bloc.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/body_guard/data/repositories/bodyguard.repository.dart';
import 'package:guardup/features/saved/saved.dart';
import 'package:mocktail/mocktail.dart';

class MockBodyguardRepository extends Mock implements BodyguardRepository {}

class MockSavedRepository extends Mock implements SavedRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(SavedReferenceType.guard);
  });

  group('BodyguardDetailsBloc', () {
    late MockBodyguardRepository mockRepo;
    late MockSavedRepository mockSaved;

    setUp(() {
      mockRepo = MockBodyguardRepository();
      mockSaved = MockSavedRepository();
    });

    const preview = BodyGuardModel(
      id: 'g1',
      name: 'Preview Guard',
      hourlyRate: 45.0,
    );

    const detailed = BodyGuardModel(
      id: 'g1',
      name: 'Detailed Guard',
      hourlyRate: 50.0,
      bio: 'Full bio',
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'emits loading then success when started without preview',
      build: () {
        when(() => mockRepo.getDetails('g1')).thenAnswer((_) async => detailed);
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsStarted()),
      expect: () => [
        const BodyguardDetailsState(status: ApiState.loading()),
        const BodyguardDetailsState(
          guard: detailed,
          status: ApiState.success(detailed),
        ),
      ],
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'keeps preview guard while loading in background and updates on success',
      build: () {
        when(() => mockRepo.getDetails('g1')).thenAnswer((_) async => detailed);
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
          preview: preview,
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsStarted()),
      expect: () => [
        const BodyguardDetailsState(
          guard: preview,
          status: ApiState.loading(previousData: preview),
        ),
        const BodyguardDetailsState(
          guard: detailed,
          status: ApiState.success(detailed),
        ),
      ],
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'emits failure with ApiException when loading fails without preview',
      build: () {
        when(() => mockRepo.getDetails('g1'))
            .thenThrow(ApiException('Bodyguard not found'));
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsStarted()),
      expect: () => [
        const BodyguardDetailsState(status: ApiState.loading()),
        isA<BodyguardDetailsState>()
            .having((s) => s.isFailure, 'isFailure', true)
            .having((s) => s.guard, 'guard', isNull)
            .having(
              (s) => s.status.errorMessageOrNull,
              'message',
              'Bodyguard not found',
            ),
      ],
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'preserves preview guard when refresh fails',
      build: () {
        when(() => mockRepo.getDetails('g1'))
            .thenThrow(ApiException('Network error'));
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
          preview: preview,
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsRefreshed()),
      expect: () => [
        const BodyguardDetailsState(
          guard: preview,
          status: ApiState.loading(previousData: preview),
        ),
        isA<BodyguardDetailsState>()
            .having((s) => s.guard, 'guard', preview)
            .having((s) => s.isFailure, 'isFailure', false)
            .having((s) => s.status.isFailure, 'status.isFailure', true),
      ],
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'emits failure when bodyguardId is empty and no preview is given',
      build: () => BodyguardDetailsBloc(
        mockRepo,
        savedRepository: mockSaved,
        getCurrentUserId: () => 'cust-1',
        bodyguardId: '',
      ),
      act: (bloc) => bloc.add(const BodyguardDetailsStarted()),
      expect: () => [
        const BodyguardDetailsState(
          status: ApiState.failure('Bodyguard not found.'),
        ),
      ],
      verify: (_) {
        verifyNever(() => mockRepo.getDetails(any()));
      },
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'save toggle flips isSaved optimistically and writes it',
      build: () {
        when(
          () => mockSaved.toggleSave(
            customerId: any(named: 'customerId'),
            referenceId: any(named: 'referenceId'),
            referenceType: any(named: 'referenceType'),
            isSaved: any(named: 'isSaved'),
          ),
        ).thenAnswer((_) async {});
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
          preview: preview,
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsSaveToggled()),
      expect: () => [
        isA<BodyguardDetailsState>()
            .having((s) => s.guard?.isSaved, 'isSaved', true)
            .having((s) => s.actionStatus.isLoading, 'loading', true),
        isA<BodyguardDetailsState>()
            .having((s) => s.guard?.isSaved, 'isSaved', true)
            .having((s) => s.actionStatus.isSuccess, 'success', true),
      ],
      verify: (_) {
        verify(
          () => mockSaved.toggleSave(
            customerId: 'cust-1',
            referenceId: 'g1',
            referenceType: SavedReferenceType.guard,
            isSaved: true,
          ),
        ).called(1);
      },
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'save toggle reverts and carries the ApiException on failure',
      build: () {
        when(
          () => mockSaved.toggleSave(
            customerId: any(named: 'customerId'),
            referenceId: any(named: 'referenceId'),
            referenceType: any(named: 'referenceType'),
            isSaved: any(named: 'isSaved'),
          ),
        ).thenThrow(ApiException('Network error'));
        return BodyguardDetailsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          bodyguardId: 'g1',
          preview: preview.copyWith(isSaved: true),
        );
      },
      act: (bloc) => bloc.add(const BodyguardDetailsSaveToggled()),
      expect: () => [
        isA<BodyguardDetailsState>().having(
          (s) => s.guard?.isSaved,
          'isSaved',
          false,
        ),
        isA<BodyguardDetailsState>()
            .having((s) => s.guard?.isSaved, 'isSaved', true)
            .having(
              (s) => s.actionStatus.errorOrNull,
              'error',
              isA<ApiException>(),
            ),
      ],
    );

    blocTest<BodyguardDetailsBloc, BodyguardDetailsState>(
      'save toggle does nothing before a guard is loaded',
      build: () => BodyguardDetailsBloc(
        mockRepo,
        savedRepository: mockSaved,
        getCurrentUserId: () => 'cust-1',
        bodyguardId: 'g1',
      ),
      act: (bloc) => bloc.add(const BodyguardDetailsSaveToggled()),
      expect: () => const <BodyguardDetailsState>[],
    );
  });
}
