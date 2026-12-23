import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/booking/bloc/location_view_link/location_view_link_cubit.dart';
import 'package:guardup/features/booking/data/enums/booking_status.enum.dart';
import 'package:guardup/features/booking/data/enums/shared_location_status.enum.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/booking_location_share.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:guardup/features/booking/presentation/widgets/booking_location_banner.widget.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements BookingRepository {}

BookingModel _booking({
  SharedLocationStatus status = SharedLocationStatus.approved,
  BookingStatus bookingStatus = BookingStatus.confirmed,
  String? token,
}) => BookingModel(
  id: 'bk',
  bookingNumber: 'BK-1',
  customerId: 'c',
  status: bookingStatus,
  createdAt: DateTime(2026, 12, 1),
  locationViewToken: token,
  locationShares: [
    BookingLocationShareModel(
      id: 'sh',
      bookingId: 'bk',
      bodyguardId: 'bg',
      status: status,
      expiresAt: DateTime.now().add(const Duration(days: 1)),
    ),
  ],
);

void main() {
  group('LocationViewLinkCubit', () {
    late _MockRepo repo;
    late LocationViewLinkCubit cubit;

    setUp(() {
      repo = _MockRepo();
      cubit = LocationViewLinkCubit(
        repo,
        webBaseUrl: 'https://example.web.app/',
      );
    });
    tearDown(() => cubit.close());

    test('share builds the /track link from the token', () async {
      when(() => repo.createLocationViewLink('bk'))
          .thenAnswer((_) async => 'abc123');
      await cubit.share('bk');
      expect(
        cubit.state.dataOrNull?.url,
        'https://example.web.app/track/abc123',
      );
    });

    test('stop succeeds without a link', () async {
      when(() => repo.stopLocationViewLink('bk')).thenAnswer((_) async {});
      await cubit.stop('bk');
      expect(cubit.state.isSuccess, isTrue);
      expect(cubit.state.dataOrNull?.url, isNull);
    });

    test('a refusal from the database is a failure', () async {
      when(() => repo.createLocationViewLink('bk'))
          .thenThrow(ApiException('Not approved.'));
      await cubit.share('bk');
      expect(cubit.state.isFailure, isTrue);
      expect(cubit.state.dataOrNull, isNull);
    });
  });

  group('BookingLocationBanner for the family link', () {
    late List<String> taps;

    Future<void> pump(
      WidgetTester tester,
      BookingModel booking, {
      bool isCustomer = true,
    }) {
      taps = [];
      // A small phone: both buttons must fit.
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: BookingLocationBanner(
                booking: booking,
                isCustomer: isCustomer,
                onShareWithFamily: () => taps.add('share'),
                onStopFamilyLink: () => taps.add('stop'),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('approved: share, and stop only once a link exists', (
      tester,
    ) async {
      await pump(tester, _booking());
      expect(find.text('Share with family'), findsOneWidget);
      expect(find.text('Stop link'), findsNothing);
      await tester.tap(find.text('Share link'));
      expect(taps, ['share']);

      await pump(tester, _booking(token: 't'));
      await tester.tap(find.text('Stop link'));
      expect(taps, ['stop']);
      expect(find.text('Share link'), findsOneWidget);
    });

    testWidgets('paused: an existing link can be stopped, not shared', (
      tester,
    ) async {
      await pump(
        tester,
        _booking(status: SharedLocationStatus.paused, token: 't'),
      );
      expect(find.text('Stop link'), findsOneWidget);
      expect(find.text('Share link'), findsNothing);
    });

    testWidgets('the provider never sees the family link actions', (
      tester,
    ) async {
      await pump(tester, _booking(token: 't'), isCustomer: false);
      expect(find.text('Share link'), findsNothing);
      expect(find.text('Stop link'), findsNothing);
    });

    test('nothing to show without approval or after the booking', () {
      bool visible(BookingModel b) =>
          BookingLocationBanner.isVisible(b, isCustomer: true);
      expect(visible(_booking(status: SharedLocationStatus.paused)), isFalse);
      expect(
        visible(_booking(bookingStatus: BookingStatus.cancelled, token: 't')),
        isFalse,
      );
    });
  });
}
