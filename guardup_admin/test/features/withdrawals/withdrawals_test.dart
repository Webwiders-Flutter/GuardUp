import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/routes/admin_navigation.dart';
import 'package:guardup_admin/core/enums/permission_action.enum.dart';
import 'package:guardup_admin/core/enums/permission_resource.enum.dart';
import 'package:guardup_admin/core/error/api_exception.dart';
import 'package:guardup_admin/features/admin_access/data/models/admin_session.model.dart';
import 'package:guardup_admin/features/admin_access/data/models/permission.model.dart';
import 'package:guardup_admin/features/withdrawals/data/enums/withdrawal_status.enum.dart';
import 'package:guardup_admin/core/repositories/base.repository.dart';
import 'package:guardup_admin/features/withdrawals/data/models/withdrawal_filters.model.dart';
import 'package:guardup_admin/features/withdrawals/data/models/withdrawal_request.model.dart';
import 'package:guardup_admin/features/withdrawals/data/repositories/withdrawal.repository.dart';
import 'package:guardup_admin/features/withdrawals/di/withdrawal.providers.dart';
import 'package:guardup_admin/features/withdrawals/presentation/screens/withdrawals_management.screen.dart';

Map<String, dynamic> _row(String id, {String status = 'pending'}) => {
  'id': id,
  'request_number': 'WD00000$id',
  'user_id': 'u1',
  'amount': 120,
  'currency': 'usd',
  'status': status,
  'rejection_reason': null,
  'transaction_id': 't1',
  'account_holder': 'John Doe',
  'bank_name': 'HDFC',
  'branch': 'Main',
  'ifsc_code': 'HDFC0001234',
  'account_number': '1234567890',
  'processed_at': null,
  'created_at': '2026-12-22T10:00:00Z',
  'user': {
    'id': 'u1',
    'name': 'Priya Sharma',
    'email': 'priya@example.com',
    'phone_code': '+91',
    'phone_number': '9876543210',
    'role': 'GUARD',
    'profile_image_url': null,
  },
};

class _FakeRepository extends Fake implements WithdrawalRepository {
  final calls = <String>[];
  Object? failWith;

  @override
  Future<({List<WithdrawalRequest> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    WithdrawalFilters filters = const WithdrawalFilters(),
    CustomQueryBuilder? customQuery,
  }) async {
    calls.add(
      'list page=$page status=${filters.status?.apiValue} '
      'search=${filters.search}',
    );
    return (data: [WithdrawalRequest.fromJson(_row('1'))], total: 1);
  }

  @override
  Future<void> accept(String id) async {
    calls.add('accept $id');
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> reject(String id, String reason) async {
    calls.add('reject $id $reason');
    if (failWith != null) throw failWith!;
  }
}

const _key = (status: null);

void main() {
  test('reads a request with its user from the list function', () {
    final request = WithdrawalRequest.fromJson(_row('1'));
    expect(request.amount, 120.0);
    expect(request.status, WithdrawalStatus.pending);
    expect(request.user.name, 'Priya Sharma');
    expect(request.bankName, 'HDFC');
  });

  test('an unknown status is treated as pending, never as paid', () {
    final request = WithdrawalRequest.fromJson(_row('1', status: 'new_thing'));
    expect(request.status, WithdrawalStatus.pending);
  });

  group('WithdrawalController', () {
    late _FakeRepository repository;
    late ProviderContainer container;

    setUp(() {
      repository = _FakeRepository();
      container = ProviderContainer(
        overrides: [withdrawalRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
    });

    test('loads the first page', () async {
      final state = await container.read(
        withdrawalControllerProvider(_key).future,
      );
      expect(state.items, hasLength(1));
      expect(state.total, 1);
      expect(repository.calls, ['list page=1 status=null search=null']);
    });

    test('rejecting sends the reason, then reloads the page', () async {
      await container.read(withdrawalControllerProvider(_key).future);
      final error = await container
          .read(withdrawalControllerProvider(_key).notifier)
          .reject('1', 'Wrong IFSC');
      expect(error, isNull);
      expect(repository.calls, contains('reject 1 Wrong IFSC'));
      expect(repository.calls.last, startsWith('list page=1'));
    });

    test('a failed accept keeps the table and returns the error', () async {
      await container.read(withdrawalControllerProvider(_key).future);
      repository.failWith = ApiException('This request was already processed');
      final error = await container
          .read(withdrawalControllerProvider(_key).notifier)
          .accept('1');
      expect(error, isA<ApiException>());
      final state = container.read(withdrawalControllerProvider(_key));
      expect(state.hasError, isFalse);
      expect(state.value?.items, hasLength(1));
    });
  });

  group('access', () {
    AdminSession session(List<Permission> permissions) =>
        AdminSession(permissions: permissions);

    test('the page needs WITHDRAWALS read', () {
      const route = WithdrawalsManagementScreen.route;
      expect(AdminNavigation.isAllowed(session(const []), route), isFalse);
      expect(
        AdminNavigation.isAllowed(
          session(const [
            Permission(
              resource: PermissionResource.withdrawals,
              action: PermissionAction.read,
            ),
          ]),
          route,
        ),
        isTrue,
      );
    });

    test('Withdrawals offers read and update only', () {
      expect(PermissionResource.withdrawals.actions, [
        PermissionAction.read,
        PermissionAction.update,
      ]);
    });
  });
}
