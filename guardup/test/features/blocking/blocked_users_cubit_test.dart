import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/blocking/bloc/blocked_users/blocked_users_cubit.dart';
import 'package:guardup/features/blocking/data/models/blocked_user.model.dart';
import 'package:guardup/features/blocking/data/repositories/user_block.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockBlocks extends Mock implements UserBlockRepository {}

const _ana = BlockedUserModel(userId: 'a', name: 'Ana');
const _ben = BlockedUserModel(userId: 'b', name: 'Ben');

void main() {
  late _MockBlocks repository;
  late BlockedUsersCubit cubit;

  setUp(() {
    repository = _MockBlocks();
    when(repository.getBlockedUsers).thenAnswer((_) async => [_ana, _ben]);
    cubit = BlockedUsersCubit(repository, userId: 'me');
  });

  tearDown(() => cubit.close());

  test('loads the blocked accounts', () async {
    await cubit.load();

    expect(cubit.state.users.dataOrNull, [_ana, _ben]);
  });

  test('a failed load carries the error', () async {
    when(repository.getBlockedUsers).thenThrow(ApiException('no network'));

    await cubit.load();

    expect(cubit.state.users.isFailure, isTrue);
    expect(cubit.state.users.errorOrNull, isA<ApiException>());
  });

  test('unblock removes the account from the list', () async {
    when(() => repository.unblock('me', 'a')).thenAnswer((_) async {});
    await cubit.load();

    await cubit.unblock('a');

    expect(cubit.state.users.dataOrNull, [_ben]);
    expect(cubit.state.unblockingIds, isEmpty);
    expect(cubit.state.action.isSuccess, isTrue);
  });

  test('a failed unblock keeps the account', () async {
    when(() => repository.unblock('me', 'a')).thenThrow(ApiException('denied'));
    await cubit.load();

    await cubit.unblock('a');

    expect(cubit.state.users.dataOrNull, [_ana, _ben]);
    expect(cubit.state.unblockingIds, isEmpty);
    expect(cubit.state.action.isFailure, isTrue);
  });
}
