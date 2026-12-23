import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/core/extensions/assistant_badge.extension.dart';
import 'package:guardup_admin/features/ask_guardup/data/models/assistant_block.model.dart';
import 'package:guardup_admin/features/ask_guardup/presentation/assistant_navigator.dart';

void main() {
  test('parses a records block from the tool layer', () {
    final block = AssistantBlock.fromJson({
      'type': 'records',
      'title': 'Bookings',
      'total': 7,
      'items': [
        {
          'title': 'GU-1001',
          'badge': {'kind': 'booking_status', 'value': 'CONFIRMED'},
          'destination': {'page': 'booking', 'id': 'b1'},
        },
      ],
    });

    final records = block as AssistantRecordsBlock;
    expect(records.total, 7);
    expect(records.items.single.destination?.page, AssistantPage.booking);
    expect(records.items.single.badge?.kind, AssistantBadgeKind.bookingStatus);
  });

  test('unknown block types and pages are safe', () {
    expect(
      AssistantBlock.fromJson({'type': 'delete_button'}),
      isA<AssistantUnknownBlock>(),
    );

    final destination = AssistantDestination.fromJson({'page': 'nowhere'});
    expect(destination.page, AssistantPage.unknown);
    expect(AssistantNavigator.locationFor(destination), isNull);
  });

  test('preselects the status on a listing', () {
    String? location(AssistantPage page, String status) =>
        AssistantNavigator.locationFor(
          AssistantDestination(page: page, status: status),
        );

    expect(
      location(AssistantPage.bodyguards, 'PENDING_APPROVAL'),
      '/users/bodyguard/pending',
    );
    expect(
      location(AssistantPage.bookings, 'CONFIRMED'),
      '/bookings?status=CONFIRMED',
    );
    expect(location(AssistantPage.ads, 'EXPIRED'), '/promotions?expired=true');
    expect(
      location(AssistantPage.reports, 'PENDING'),
      '/reports?status=PENDING',
    );
    expect(
      location(AssistantPage.withdrawals, 'pending'),
      '/withdrawals?status=pending',
    );
    expect(
      location(AssistantPage.transactions, 'rejected'),
      '/transactions?status=rejected',
    );
    // Customers have no pending list, so the role's default list opens.
    expect(
      location(AssistantPage.customers, 'PENDING_APPROVAL'),
      '/users/customer',
    );
  });

  test('preselects the reason on the transactions page', () {
    final destination = AssistantDestination.fromJson({
      'page': 'transactions',
      'reason': 'booking_refund',
    });
    expect(
      AssistantNavigator.locationFor(destination),
      '/transactions?reason=booking_refund',
    );
    expect(
      AssistantNavigator.locationFor(
        const AssistantDestination(page: AssistantPage.transactions),
      ),
      '/transactions',
    );
    // A reason this build does not know opens the whole list.
    expect(
      AssistantNavigator.locationFor(
        const AssistantDestination(
          page: AssistantPage.transactions,
          reason: 'lottery',
        ),
      ),
      '/transactions',
    );
  });

  test('every page of the server opens something or is a record', () {
    const records = {
      AssistantPage.user,
      AssistantPage.companyBodyguard,
      AssistantPage.booking,
      AssistantPage.report,
      AssistantPage.unknown,
    };
    for (final page in AssistantPage.values) {
      expect(
        AssistantNavigator.locationFor(AssistantDestination(page: page)),
        records.contains(page) ? isNull : isNotNull,
        reason: page.name,
      );
    }
  });

  testWidgets('shows a badge for a withdrawal status', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    AssistantBadge badge(String value) =>
        AssistantBadge(kind: AssistantBadgeKind.withdrawalStatus, value: value);
    expect(badge('pending').display(context)?.label, 'Pending');
    expect(badge('lost').display(context), isNull);
  });
}
