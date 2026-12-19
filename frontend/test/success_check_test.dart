import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/shared/widgets/success_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('The success card shows a tick and closes by itself', (
    tester,
  ) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await showSuccess(context, title: 'Order placed');
              done = true;
            },
            child: const Text('Go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('success-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('success-check')), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('success-card')), findsNothing);
    expect(done, isTrue);
  });
}
