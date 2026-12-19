import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/shared/widgets/gradient_button.dart';
import 'package:clicksone_app/shared/widgets/loading_dots.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a loading button shows moving dots and ignores taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Scaffold(
          body: GradientButton(
            label: 'Signing in',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    expect(find.byType(LoadingDots), findsOneWidget);
    expect(find.text('Signing in'), findsOneWidget);

    // The dots move between frames.
    final first = tester.getTopLeft(find.byType(Container).first).dy;
    await tester.pump(const Duration(milliseconds: 200));
    final later = tester.getTopLeft(find.byType(Container).first).dy;
    expect(first, isNot(equals(later)));

    await tester.tap(find.text('Signing in'));
    expect(taps, 0);
  });

  testWidgets('a normal button has no dots', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Scaffold(
          body: GradientButton(label: 'Sign In', onPressed: () {}),
        ),
      ),
    );
    expect(find.byType(LoadingDots), findsNothing);
  });
}
