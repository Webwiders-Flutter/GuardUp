import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/notifications/data/models/notification_filters.model.dart';
import 'package:guardup/features/notifications/data/repositories/notification.repository.dart';
import 'package:guardup/features/payments/bloc/transactions/transactions_bloc.dart';
import 'package:guardup/features/payments/data/repositories/transaction.repository.dart';
import 'package:guardup/features/promotions/presentation/widgets/company_ads_gate.widget.dart';
import 'package:guardup/features/settings/bloc/admin_settings_cubit.dart';
import 'package:guardup/features/settings/data/models/admin_settings.model.dart';
import 'package:guardup/features/settings/data/repositories/admin_settings.repository.dart';
import 'package:guardup/shared/bloc/pagination/pagination_event.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSettingsRepository extends Mock implements AdminSettingsRepository {}

/// Captures the real requests, to check exactly what is sent to Supabase.
({SupabaseClient client, List<Uri> requests}) _capturingClient() {
  final requests = <Uri>[];
  final client = SupabaseClient(
    'https://example.supabase.co',
    'anon-key',
    httpClient: MockClient((request) async {
      requests.add(request.url);
      return http.Response(
        jsonEncode(const <Object>[]),
        200,
        request: request,
        headers: {'content-type': 'application/json', 'content-range': '*/0'},
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  return (client: client, requests: requests);
}

void main() {
  const noAdPayments = '(reference_type.is.null,reference_type.neq.promotion)';
  const noAdPaymentNotifications =
      '(data->>reference_type.is.null,data->>reference_type.neq.promotion)';
  const noAdTypes =
      'not.in.(PROMOTION_CREATED,PROMOTION_SUSPENDED,PROMOTION_RESTORED)';

  test('ads are shown unless the setting says otherwise', () {
    expect(AdminSettingsModel.fromJson({'id': 's'}).showCompanyAd, isTrue);
    expect(
      AdminSettingsModel.fromJson({'id': 's', 'show_company_ad': false})
          .showCompanyAd,
      isFalse,
    );
  });

  test('ad transactions are left out by the query, next to a search', () async {
    final c = _capturingClient();
    final repository = TransactionRepository(c.client);
    await repository.getForUser(userId: 'u1');
    await repository.getForUser(userId: 'u1', includeAds: false, search: 'pi');

    expect(c.requests.first.queryParametersAll['or'], isNull);
    final filters = c.requests.last.queryParametersAll['or']!;
    expect(filters, hasLength(2));
    expect(filters, contains(noAdPayments));
  });

  test('the wallet follows the setting and loads again on a change', () async {
    final c = _capturingClient();
    var showAds = true;
    final changes = StreamController<bool>();
    final bloc = TransactionsBloc(
      TransactionRepository(c.client),
      getUserId: () => 'u1',
      getShowAds: () => showAds,
      showAdsChanges: changes.stream,
    )..add(const PaginationLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    showAds = false;
    changes.add(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(c.requests, hasLength(2));
    expect(c.requests.first.queryParametersAll['or'], isNull);
    expect(c.requests.last.queryParametersAll['or'], [noAdPayments]);
    await bloc.close();
    await changes.close();
  });

  test('ad notifications are left out of the list and the badge', () async {
    final c = _capturingClient();
    final repository = NotificationRepository(c.client);
    await repository.getPaginated(
      page: 1,
      pageSize: 10,
      filters: const NotificationFilters(userId: 'u1'),
    );
    await repository.getUnreadCount('u1');
    for (final uri in c.requests) {
      expect(uri.queryParametersAll['type'], isNull);
      expect(uri.queryParametersAll['or'], isNull);
    }

    c.requests.clear();
    await repository.getPaginated(
      page: 1,
      pageSize: 10,
      filters: const NotificationFilters(userId: 'u1', includeAds: false),
    );
    await repository.getUnreadCount('u1', includeAds: false);
    expect(c.requests, hasLength(2));
    for (final uri in c.requests) {
      expect(uri.queryParametersAll['type'], [noAdTypes]);
      expect(uri.queryParametersAll['or'], [noAdPaymentNotifications]);
    }
  });

  testWidgets('CompanyAdsGate hides and shows while the app is open', (
    tester,
  ) async {
    final repository = _MockSettingsRepository();
    final settings = StreamController<AdminSettingsModel>();
    when(repository.getSettings).thenAnswer(
      (_) async => const AdminSettingsModel(id: 's', showCompanyAd: false),
    );
    when(repository.streamSettings).thenAnswer((_) => settings.stream);
    final cubit = AdminSettingsCubit(repository);
    await cubit.init();
    final changes = <bool>[];
    final sub = cubit.showCompanyAdChanges.listen(changes.add);

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: CompanyAdsGate(child: Text('ad')),
        ),
      ),
    );
    expect(find.text('ad'), findsNothing);

    settings.add(const AdminSettingsModel(id: 's'));
    await tester.pumpAndSettle();
    expect(find.text('ad'), findsOneWidget);

    // Another setting changed: nothing to reload.
    settings.add(const AdminSettingsModel(id: 's', adFee: 5));
    await tester.pumpAndSettle();
    expect(changes, [true]);

    await tester.pumpWidget(const SizedBox());
    unawaited(sub.cancel());
    unawaited(cubit.close());
    unawaited(settings.close());
  });
}
