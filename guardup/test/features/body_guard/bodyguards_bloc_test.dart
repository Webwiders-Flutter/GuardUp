import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/app_constants.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/auth/data/enums/user_status.enum.dart';
import 'package:guardup/features/body_guard/bloc/bodyguards/bodyguards_bloc.dart';
import 'package:guardup/features/body_guard/data/enums/bodyguard_availability_status.enum.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/body_guard/data/models/bodyguard_filters.model.dart';
import 'package:guardup/features/body_guard/data/repositories/bodyguard.repository.dart';
import 'package:guardup/features/booking/data/models/booking_period.model.dart';
import 'package:guardup/features/saved/saved.dart';
import 'package:guardup/shared/bloc/pagination/pagination.dart';
import 'package:guardup/shared/widgets/pagination/pagination.state.dart';
import 'package:mocktail/mocktail.dart';

class MockBodyguardRepository extends Mock implements BodyguardRepository {}

class FakeBodyguardFilters extends Fake implements BodyguardFilters {}

class MockSavedRepository extends Mock implements SavedRepository {}

BodyGuardModel _makeGuard(String id) =>
    BodyGuardModel(id: id, name: 'Guard $id', hourlyRate: 50.0);

void main() {
  setUpAll(() {
    registerFallbackValue(FakeBodyguardFilters());
    registerFallbackValue(SavedReferenceType.guard);
  });

  group('BodyguardsBloc', () {
    late MockBodyguardRepository mockRepo;
    late MockSavedRepository mockSaved;
    late StreamController<SavedChange> savedChanges;

    setUp(() {
      mockRepo = MockBodyguardRepository();
      mockSaved = MockSavedRepository();
      savedChanges = StreamController<SavedChange>.broadcast();
      when(() => mockSaved.changes).thenAnswer((_) => savedChanges.stream);
    });

    tearDown(() => savedChanges.close());

    test('initial state defaults to ACTIVE solo guards', () {
      final bloc = BodyguardsBloc(
        mockRepo,
        savedRepository: mockSaved,
        getCurrentUserId: () => 'cust-1',
      );
      expect(bloc.state.filters, BodyguardFilters.customerDefault);
      bloc.close();
    });

    blocTest<BodyguardsBloc, BodyguardsState>(
      'loads page 1 with initialFilters',
      build: () {
        when(
          () => mockRepo.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: [_makeGuard('g1')], total: 1));
        return BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          initialFilters: const BodyguardFilters(
            companyIds: ['comp-1'],
            statuses: [UserStatus.active],
          ),
        );
      },
      act: (bloc) => bloc.add(const PaginationLoadRequested()),
      expect: () => [
        isA<BodyguardsState>().having(
          (s) => s.pagination.isLoading,
          'isLoading',
          true,
        ),
        isA<BodyguardsState>()
            .having((s) => s.pagination.status.isSuccess, 'isSuccess', true)
            .having((s) => s.pagination.items.length, 'items length', 1)
            .having((s) => s.pagination.items.first.id, 'first id', 'g1'),
      ],
      verify: (_) {
        verify(
          () => mockRepo.getPaginated(
            page: 1,
            pageSize: AppConstants.paginationLimit,
            filters: const BodyguardFilters(
              companyIds: ['comp-1'],
              statuses: [UserStatus.active],
            ),
            search: null,
          ),
        ).called(1);
      },
    );

    final period = BookingPeriod(
      startDate: DateTime(2026, 12, 5),
      endDate: DateTime(2026, 12, 7),
      startHour: 10,
      endHour: 14,
    );

    blocTest<BodyguardsBloc, BodyguardsState>(
      'loads with period filter set in initialFilters',
      build: () {
        when(
          () => mockRepo.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: [_makeGuard('g2')], total: 1));
        return BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          initialFilters: BodyguardFilters(
            companyIds: ['comp-1'],
            statuses: const [UserStatus.active],
            period: period,
          ),
        );
      },
      act: (bloc) => bloc.add(const PaginationLoadRequested()),
      expect: () => [
        isA<BodyguardsState>().having(
          (s) => s.pagination.isLoading,
          'isLoading',
          true,
        ),
        isA<BodyguardsState>()
            .having((s) => s.pagination.status.isSuccess, 'isSuccess', true)
            .having((s) => s.pagination.items.first.id, 'first id', 'g2'),
      ],
      verify: (_) {
        verify(
          () => mockRepo.getPaginated(
            page: 1,
            pageSize: AppConstants.paginationLimit,
            filters: BodyguardFilters(
              companyIds: ['comp-1'],
              statuses: const [UserStatus.active],
              period: period,
            ),
            search: null,
          ),
        ).called(1);
      },
    );

    blocTest<BodyguardsBloc, BodyguardsState>(
      'BodyguardsFiltersChanged updates filters and reloads page 1',
      build: () {
        when(
          () => mockRepo.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: [_makeGuard('g2')], total: 1));
        return BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
        );
      },
      act: (bloc) => bloc.add(
        const BodyguardsFiltersChanged(
          BodyguardFilters(
            statuses: [UserStatus.active],
            availability: BodyguardAvailabilityStatus.available,
          ),
        ),
      ),
      expect: () => [
        isA<BodyguardsState>().having(
          (s) => s.filters.availability,
          'availability',
          BodyguardAvailabilityStatus.available,
        ),
        isA<BodyguardsState>().having(
          (s) => s.pagination.isLoading,
          'isLoading',
          true,
        ),
        isA<BodyguardsState>().having(
          (s) => s.pagination.status.isSuccess,
          'isSuccess',
          true,
        ),
      ],
      verify: (_) {
        verify(
          () => mockRepo.getPaginated(
            page: 1,
            pageSize: AppConstants.paginationLimit,
            filters: const BodyguardFilters(
              statuses: [UserStatus.active],
              availability: BodyguardAvailabilityStatus.available,
            ),
            search: null,
          ),
        ).called(1);
      },
    );

    blocTest<BodyguardsBloc, BodyguardsState>(
      'search trims query and passes to repository',
      build: () {
        when(
          () => mockRepo.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: <BodyGuardModel>[], total: 0));
        return BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
        );
      },
      act: (bloc) => bloc.add(const PaginationSearchChanged('  john  ')),
      verify: (_) {
        verify(
          () => mockRepo.getPaginated(
            page: 1,
            pageSize: AppConstants.paginationLimit,
            filters: BodyguardFilters.customerDefault,
            search: 'john',
          ),
        ).called(1);
      },
    );

    blocTest<BodyguardsBloc, BodyguardsState>(
      'emits failure carrying ApiException when repository throws',
      build: () {
        when(
          () => mockRepo.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenThrow(ApiException('Database error', type: ApiErrorType.server));
        return BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
        );
      },
      act: (bloc) => bloc.add(const PaginationLoadRequested()),
      expect: () => [
        isA<BodyguardsState>().having(
          (s) => s.pagination.isLoading,
          'isLoading',
          true,
        ),
        isA<BodyguardsState>().having(
          (s) => s.pagination.status,
          'status',
          isA<ApiFailure<void>>()
              .having((f) => f.message, 'message', 'Database error')
              .having((f) => f.error, 'error', isA<ApiException>()),
        ),
      ],
    );

    group('save toggle', () {
      BodyguardsState seeded(
        List<BodyGuardModel> items, {
        BodyguardFilters filters = BodyguardFilters.customerDefault,
      }) => BodyguardsState(
        filters: filters,
        pagination: PaginationState<BodyGuardModel>(
          items: items,
          total: items.length,
          page: 1,
          status: const ApiState.success(null),
        ),
      );

      void stubToggle() => when(
        () => mockSaved.toggleSave(
          customerId: any(named: 'customerId'),
          referenceId: any(named: 'referenceId'),
          referenceType: any(named: 'referenceType'),
          isSaved: any(named: 'isSaved'),
        ),
      ).thenAnswer((_) async {});

      blocTest<BodyguardsBloc, BodyguardsState>(
        'saves optimistically and writes the target state',
        build: () {
          stubToggle();
          return BodyguardsBloc(
            mockRepo,
            savedRepository: mockSaved,
            getCurrentUserId: () => 'cust-1',
          );
        },
        seed: () => seeded([_makeGuard('g1')]),
        act: (bloc) => bloc.add(BodyguardSaveToggled(_makeGuard('g1'))),
        expect: () => [
          isA<BodyguardsState>()
              .having((s) => s.pagination.items.first.isSaved, 'isSaved', true)
              .having((s) => s.actionStatus.isLoading, 'loading', true),
          isA<BodyguardsState>()
              .having((s) => s.pagination.items.first.isSaved, 'isSaved', true)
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

      blocTest<BodyguardsBloc, BodyguardsState>(
        'reverts the heart and carries the ApiException when the write fails',
        build: () {
          when(
            () => mockSaved.toggleSave(
              customerId: any(named: 'customerId'),
              referenceId: any(named: 'referenceId'),
              referenceType: any(named: 'referenceType'),
              isSaved: any(named: 'isSaved'),
            ),
          ).thenThrow(ApiException('Network error'));
          return BodyguardsBloc(
            mockRepo,
            savedRepository: mockSaved,
            getCurrentUserId: () => 'cust-1',
          );
        },
        seed: () => seeded([_makeGuard('g1').copyWith(isSaved: true)]),
        act: (bloc) => bloc.add(BodyguardSaveToggled(_makeGuard('g1'))),
        expect: () => [
          isA<BodyguardsState>().having(
            (s) => s.pagination.items.first.isSaved,
            'isSaved',
            false,
          ),
          isA<BodyguardsState>()
              .having((s) => s.pagination.items.first.isSaved, 'isSaved', true)
              .having(
                (s) => s.actionStatus.errorOrNull,
                'error',
                isA<ApiException>(),
              ),
        ],
      );

      blocTest<BodyguardsBloc, BodyguardsState>(
        'fails without writing when there is no signed-in customer',
        build: () => BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => null,
        ),
        seed: () => seeded([_makeGuard('g1')]),
        act: (bloc) => bloc.add(BodyguardSaveToggled(_makeGuard('g1'))),
        expect: () => [
          isA<BodyguardsState>().having(
            (s) => s.pagination.items.first.isSaved,
            'isSaved',
            true,
          ),
          isA<BodyguardsState>()
              .having((s) => s.pagination.items.first.isSaved, 'isSaved', false)
              .having((s) => s.actionStatus.isFailure, 'failure', true),
        ],
        verify: (_) {
          verifyNever(
            () => mockSaved.toggleSave(
              customerId: any(named: 'customerId'),
              referenceId: any(named: 'referenceId'),
              referenceType: any(named: 'referenceType'),
              isSaved: any(named: 'isSaved'),
            ),
          );
        },
      );

      blocTest<BodyguardsBloc, BodyguardsState>(
        'syncs the heart from a save made on another screen',
        build: () => BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
        ),
        seed: () => seeded([_makeGuard('g1'), _makeGuard('g2')]),
        act: (_) => savedChanges.add(
          const SavedChange(
            referenceId: 'g2',
            referenceType: SavedReferenceType.guard,
            isSaved: true,
          ),
        ),
        expect: () => [
          isA<BodyguardsState>().having(
            (s) => s.pagination.items.map((g) => g.isSaved).toList(),
            'isSaved',
            [false, true],
          ),
        ],
      );

      blocTest<BodyguardsBloc, BodyguardsState>(
        'ignores company saves',
        build: () => BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
        ),
        seed: () => seeded([_makeGuard('g1')]),
        act: (_) => savedChanges.add(
          const SavedChange(
            referenceId: 'g1',
            referenceType: SavedReferenceType.company,
            isSaved: true,
          ),
        ),
        expect: () => const <BodyguardsState>[],
      );

      blocTest<BodyguardsBloc, BodyguardsState>(
        'My Guards drops a guard unsaved anywhere',
        build: () => BodyguardsBloc(
          mockRepo,
          savedRepository: mockSaved,
          getCurrentUserId: () => 'cust-1',
          initialFilters: BodyguardFilters.myGuards,
        ),
        seed: () => seeded([
          _makeGuard('g1').copyWith(isSaved: true),
          _makeGuard('g2').copyWith(isSaved: true),
        ], filters: BodyguardFilters.myGuards),
        act: (_) => savedChanges.add(
          const SavedChange(
            referenceId: 'g1',
            referenceType: SavedReferenceType.guard,
            isSaved: false,
          ),
        ),
        expect: () => [
          isA<BodyguardsState>()
              .having(
                (s) => s.pagination.items.map((g) => g.id).toList(),
                'ids',
                ['g2'],
              )
              .having((s) => s.pagination.total, 'total', 1),
        ],
      );

      blocTest<BodyguardsBloc, BodyguardsState>(
        'My Guards reloads when a guard it does not list is saved',
        build: () {
          when(
            () => mockRepo.getPaginated(
              page: any(named: 'page'),
              pageSize: any(named: 'pageSize'),
              filters: any(named: 'filters'),
              search: any(named: 'search'),
            ),
          ).thenAnswer(
            (_) async => (
              data: [
                _makeGuard('g1').copyWith(isSaved: true),
                _makeGuard('g9').copyWith(isSaved: true),
              ],
              total: 2,
            ),
          );
          return BodyguardsBloc(
            mockRepo,
            savedRepository: mockSaved,
            getCurrentUserId: () => 'cust-1',
            initialFilters: BodyguardFilters.myGuards,
          );
        },
        seed: () => seeded([
          _makeGuard('g1').copyWith(isSaved: true),
        ], filters: BodyguardFilters.myGuards),
        act: (_) => savedChanges.add(
          const SavedChange(
            referenceId: 'g9',
            referenceType: SavedReferenceType.guard,
            isSaved: true,
          ),
        ),
        expect: () => [
          isA<BodyguardsState>().having(
            (s) => s.pagination.isLoading,
            'isLoading',
            true,
          ),
          isA<BodyguardsState>().having(
            (s) => s.pagination.items.map((g) => g.id).toList(),
            'ids',
            ['g1', 'g9'],
          ),
        ],
        verify: (_) {
          verify(
            () => mockRepo.getPaginated(
              page: 1,
              pageSize: AppConstants.paginationLimit,
              filters: BodyguardFilters.myGuards,
              search: null,
            ),
          ).called(1);
        },
      );
    });
  });
}
