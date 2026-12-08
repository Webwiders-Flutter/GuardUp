import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/blocking/bloc/user_block/user_block_cubit.dart';
import 'package:guardup/features/blocking/data/models/user_block.model.dart';
import 'package:guardup/features/blocking/data/repositories/user_block.repository.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockBlocks extends Mock implements UserBlockRepository {}

class _MockBookings extends Mock implements BookingRepository {}

const _mine = UserBlockModel(id: 'x', blockerId: 'me', blockedId: 'peer');
const _theirs = UserBlockModel(id: 'y', blockerId: 'peer', blockedId: 'me');

void main() {
  late _MockBlocks repository;
  late _MockBookings bookings;
  late StreamController<void> changes;
  late StreamController<String> deleted;
  late UserBlockCubit cubit;
  late List<UserBlockModel> rows;

  setUp(() {
    repository = _MockBlocks();
    changes = StreamController<void>.broadcast();
    deleted = StreamController<String>.broadcast();
    rows = [];
    when(() => repository.watchChanges()).thenAnswer((_) => changes.stream);
    when(() => repository.watchDeleted()).thenAnswer((_) => deleted.stream);
    when(() => repository.getBetween('me', 'peer'))
        .thenAnswer((_) async => rows);
    when(() => repository.block('me', 'peer'))
        .thenAnswer((_) async => rows = [...rows, _mine]);
    when(() => repository.unblock('me', 'peer')).thenAnswer(
      (_) async => rows = rows.where((r) => r.blockerId != 'me').toList(),
    );
    bookings = _MockBookings();
    cubit = UserBlockCubit(repository, bookings, userId: 'me');
  });

  tearDown(() async {
    await cubit.close();
    await changes.close();
    await deleted.close();
  });

  test('toggle blocks, then unblocks', () async {
    await cubit.open('peer');
    expect(cubit.state.isBlocked, isFalse);

    await cubit.toggle();
    expect(cubit.state.isBlockedByMe, isTrue);
    expect(cubit.state.hasBlockedMe, isFalse);

    await cubit.toggle();
    expect(cubit.state.isBlocked, isFalse);
  });

  test("unblocking leaves the other party's block", () async {
    rows = [_mine, _theirs];
    await cubit.open('peer');

    await cubit.unblock();

    expect(cubit.state.isBlockedByMe, isFalse);
    expect(cubit.state.hasBlockedMe, isTrue);
  });

  test('follows the other party blocking and unblocking', () async {
    await cubit.open('peer');

    rows = [_theirs];
    changes.add(null);
    await pumpEventQueue();
    expect(cubit.state.hasBlockedMe, isTrue);

    rows = [];
    deleted.add('someone-else');
    await pumpEventQueue();
    expect(cubit.state.hasBlockedMe, isTrue);

    deleted.add('y');
    await pumpEventQueue();
    expect(cubit.state.hasBlockedMe, isFalse);
  });

  test('a failed block reports the error and changes nothing', () async {
    when(() => repository.block('me', 'peer'))
        .thenThrow(ApiException('offline'));
    await cubit.open('peer');

    await cubit.block();

    expect(cubit.state.action.errorMessageOrNull, 'offline');
    expect(cubit.state.isBlocked, isFalse);
  });

  test('lists the pending bookings without blocking', () async {
    when(() => bookings.getPendingBookingsWith('peer'))
        .thenAnswer((_) async => const []);
    await cubit.open('peer');

    expect(await cubit.getPendingBookings(), isEmpty);
    expect(cubit.state.action.isLoading, isFalse);
    verifyNever(() => repository.block(any(), any()));
  });
}
