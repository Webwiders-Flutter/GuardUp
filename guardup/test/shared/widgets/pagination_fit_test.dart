import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/shared/widgets/pagination/app_pagination.dart';
import 'package:guardup/shared/widgets/pagination/pagination.state.dart';

void main() {
  Future<double> heightFor(WidgetTester tester, int count) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: AppPagination<int>.list(
                state: PaginationState<int>(
                  items: List.generate(count, (i) => i),
                  total: count,
                  pageSize: 100,
                  status: const PaginationState<int>().status,
                ),
                shrinkWrap: true,
                scrollWhenShrunk: true,
                itemBuilder: (_, item, _) => const SizedBox(height: 50),
              ),
            ),
          ),
        ),
      ),
    );
    return tester.getSize(find.byType(ListView)).height;
  }

  testWidgets('is as tall as its items, up to the limit', (tester) async {
    expect(await heightFor(tester, 2), 100);
    expect(await heightFor(tester, 30), 400);
  });
}
