import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/app/theme/colors/app_colors.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/booking/bloc/location_share_link/location_share_link_cubit.dart';
import 'package:guardup/features/booking/data/enums/booking_status.enum.dart';
import 'package:guardup/features/booking/data/enums/shared_location_status.enum.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/booking_location_share.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:guardup/features/booking/presentation/widgets/guard_location_link.widget.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements BookingRepository {}

void main() {
  widgetTests();
  group('LocationShareLinkCubit', () {
    late _MockRepo repo;

    setUp(() => repo = _MockRepo());

    test('builds the link from the token and the web host', () async {
      when(
        () => repo.createLocationShareLink(
          bookingId: any(named: 'bookingId'),
          bodyguardId: any(named: 'bodyguardId'),
        ),
      ).thenAnswer((_) async => 'abc123');
      final cubit = LocationShareLinkCubit(
        repo,
        webBaseUrl: 'https://example.web.app/',
      );

      await cubit.create(bookingId: 'bk', bodyguardId: 'bg');

      final link = cubit.state.dataOrNull!;
      expect(link.url, 'https://example.web.app/share-location/abc123');
      expect(link.bodyguardId, 'bg');
      await cubit.close();
    });

    test('a refusal from the database is a failure, not a link', () async {
      when(
        () => repo.createLocationShareLink(
          bookingId: any(named: 'bookingId'),
          bodyguardId: any(named: 'bodyguardId'),
        ),
      ).thenThrow(ApiException('Not allowed.'));
      final cubit = LocationShareLinkCubit(repo, webBaseUrl: 'https://x');

      await cubit.create(bookingId: 'bk', bodyguardId: 'bg');

      expect(cubit.state.isFailure, isTrue);
      expect(cubit.state.dataOrNull, isNull);
      await cubit.close();
    });
  });

  group('GuardLocationLink.canShare', () {
    const managed = BodyGuardModel(id: 'bg_1', companyId: 'co');
    const selfRegistered = BodyGuardModel(id: 'bg_1', userId: 'u1');

    BookingModel booking({
      SharedLocationStatus status = SharedLocationStatus.approved,
      Duration expiresIn = const Duration(days: 1),
      BookingStatus bookingStatus = BookingStatus.confirmed,
      String bodyguardId = 'bg_1',
    }) => BookingModel(
      id: 'bk',
      bookingNumber: 'BK-1',
      customerId: 'c',
      status: bookingStatus,
      createdAt: DateTime(2026, 12, 1),
      locationShares: [
        BookingLocationShareModel(
          id: 'sh',
          bookingId: 'bk',
          bodyguardId: bodyguardId,
          status: status,
          expiresAt: DateTime.now().add(expiresIn),
        ),
      ],
    );

    test('approved, unexpired, company-managed guard: yes', () {
      expect(GuardLocationLink.canShare(booking(), managed), isTrue);
    });

    test('anything else: no', () {
      expect(
        GuardLocationLink.canShare(
          booking(status: SharedLocationStatus.pending),
          managed,
        ),
        isFalse,
      );
      expect(
        GuardLocationLink.canShare(
          booking(expiresIn: const Duration(minutes: -1)),
          managed,
        ),
        isFalse,
      );
      expect(
        GuardLocationLink.canShare(
          booking(bookingStatus: BookingStatus.cancelled),
          managed,
        ),
        isFalse,
      );
      expect(
        GuardLocationLink.canShare(booking(bodyguardId: 'other'), managed),
        isFalse,
      );
      // A guard with an account shares from the app, not from a link.
      expect(GuardLocationLink.canShare(booking(), selfRegistered), isFalse);
    });
  });
}

class _MockLinkCubit extends MockCubit<ApiState<GuardShareLink>>
    implements LocationShareLinkCubit {}

void widgetTests() {
  testWidgets('the Share location link text is in the primary color', (
    tester,
  ) async {
    final cubit = _MockLinkCubit();
    when(() => cubit.state).thenReturn(const ApiState.initial());
    final booking = BookingModel(
      id: 'bk',
      bookingNumber: 'BK-1',
      customerId: 'c',
      status: BookingStatus.confirmed,
      createdAt: DateTime(2026, 12, 1),
      locationShares: [
        BookingLocationShareModel(
          id: 'sh',
          bookingId: 'bk',
          bodyguardId: 'bg_1',
          status: SharedLocationStatus.approved,
          expiresAt: DateTime.now().add(const Duration(days: 1)),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BlocProvider<LocationShareLinkCubit>.value(
            value: cubit,
            child: GuardLocationLink(
              booking: booking,
              guard: const BodyGuardModel(id: 'bg_1', companyId: 'co'),
            ),
          ),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('Share location link'));
    expect(text.style?.color, AppColors.primary);
  });
}
