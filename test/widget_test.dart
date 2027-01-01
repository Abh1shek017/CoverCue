import 'package:covercue/app/app.dart';
import 'package:covercue/core/constants/app_constants.dart';
import 'package:covercue/core/providers/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CoverCue foundation shell renders and toggles theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          networkStatusProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: const CoverCueApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(AppConstants.appTagline, isEmpty);
    expect(find.text('Phase 1 foundation ready'), findsOneWidget);
    expect(find.text('Local Demo Mode'), findsWidgets);
    expect(find.text('Light · Espresso & Gold'), findsOneWidget);

    await tester.tap(find.byTooltip('Switch to Dark theme'));
    await tester.pumpAndSettle();

    expect(find.text('Dark · Espresso & Gold'), findsOneWidget);
  });
}
