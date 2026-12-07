import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/admin_settings.extension.dart';
import 'package:guardup/core/extensions/number.extension.dart';
import 'package:guardup/features/settings/settings.dart';
import 'package:guardup/gen/app_localizations.dart';

void main() {
  const limited = AdminSettingsModel(
    id: '1',
    minimumHourlyRate: 20,
    maximumHourlyRate: 100,
  );

  test('reads the limits from the database columns', () {
    final settings = AdminSettingsModel.fromJson({
      'id': '1',
      'minimum_hourly_rate': 20,
      'maximum_hourly_rate': 99.5,
    });

    expect(settings.minimumHourlyRate, 20);
    expect(settings.maximumHourlyRate, 99.5);
  });

  test('a rate input keeps its decimals', () {
    expect(60.0.toRateInput, '60');
    expect(60.5.toRateInput, '60.50');
  });

  testWidgets('validates the rate against the limits', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    String? validate(AdminSettingsModel settings, String value) =>
        settings.validateHourlyRate(context, value);

    expect(validate(limited, '20'), isNull);
    expect(validate(limited, '100'), isNull);
    expect(validate(limited, '19.99'), contains(r'$20'));
    expect(validate(limited, '101'), contains(r'$100'));
    expect(validate(limited, ''), isNotNull);
    expect(validate(AdminSettingsModel.initial(), '5000'), isNull);
    expect(validate(AdminSettingsModel.initial(), '0'), isNotNull);
  });
}
