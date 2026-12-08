import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/reports/bloc/report_user/report_user_cubit.dart';
import 'package:guardup/features/reports/data/enums/user_report_reason.enum.dart';
import 'package:guardup/features/reports/data/models/create_user_report_request.model.dart';
import 'package:guardup/features/reports/data/repositories/user_report.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockReports extends Mock implements UserReportRepository {}

const _request = CreateUserReportRequest(
  reporterId: 'me',
  reportedUserId: 'peer',
  bookingId: 'b1',
  reason: UserReportReason.noShow,
  description: '  ',
);

void main() {
  late _MockReports repository;
  late ReportUserCubit cubit;

  setUp(() {
    repository = _MockReports();
    cubit = ReportUserCubit(repository);
  });

  tearDown(() => cubit.close());

  test('the payload uses API values and drops blank details', () {
    expect(_request.toJson(), {
      'reporter_id': 'me',
      'reported_user_id': 'peer',
      'booking_id': 'b1',
      'reason': 'NO_SHOW',
    });
  });

  test('a report is submitted once', () async {
    when(() => repository.submit(_request)).thenAnswer((_) async {});

    await cubit.submit(_request);
    await cubit.submit(_request);

    expect(cubit.state.isSuccess, isTrue);
    verify(() => repository.submit(_request)).called(1);
  });

  test('a failure keeps the error and allows another try', () async {
    when(() => repository.submit(_request)).thenThrow(ApiException('offline'));

    await cubit.submit(_request);
    expect(cubit.state.errorMessageOrNull, 'offline');

    when(() => repository.submit(_request)).thenAnswer((_) async {});
    await cubit.submit(_request);
    expect(cubit.state.isSuccess, isTrue);
  });
}
