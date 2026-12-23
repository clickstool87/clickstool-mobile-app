import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/core/theme/page_transitions.dart';
import 'package:clicksone_app/shared/widgets/motion.dart';
import 'package:clicksone_app/shared/widgets/scroll_effects.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: AppThemes.light,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: child),
  ),
);

double opacityOf(WidgetTester tester, String text) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first,
    )
    .opacity;

void main() {
  testWidgets('Items come in one after another and end fully visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Column(
          children: staggered([
            const Text('A'),
            const SizedBox(height: 8),
            const Text('B'),
          ]),
        ),
      ),
    );
    // Spacing boxes are left alone; both items are wrapped.
    expect(find.byType(FadeSlideIn), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacityOf(tester, 'A'), greaterThan(opacityOf(tester, 'B')));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'A'), 1);
    expect(opacityOf(tester, 'B'), 1);
  });

  testWidgets('Reduce Motion shows items at once', (tester) async {
    await tester.pumpWidget(
      app(const FadeSlideIn(index: 5, child: Text('A')), reduceMotion: true),
    );
    expect(opacityOf(tester, 'A'), 1);
  });

  testWidgets('Rows far down a list are not animated', (tester) async {
    await tester.pumpWidget(
      app(const FadeSlideIn(index: 40, child: Text('Z'))),
    );
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('A number counts up to its value', (tester) async {
    await tester.pumpWidget(
      app(CountUp(value: 7, builder: (context, n) => Text('$n active'))),
    );
    expect(find.text('0 active'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('7 active'), findsOneWidget);
  });

  testWidgets('The bell wiggles only when the count goes up', (tester) async {
    double angle() => tester
        .widget<Transform>(
          find
              .ancestor(
                of: find.byIcon(Icons.notifications),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[1]
        .abs();
    Widget bell(int n) => app(
      ShakeOnIncrease(trigger: n, child: const Icon(Icons.notifications)),
    );
    await tester.pumpWidget(bell(1));
    await tester.pumpWidget(bell(0));
    await tester.pump(const Duration(milliseconds: 60));
    expect(angle(), 0);
    await tester.pumpWidget(bell(2));
    await tester.pump(const Duration(milliseconds: 60));
    expect(angle(), greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('The pulse stops after a few breaths', (tester) async {
    await tester.pumpWidget(
      app(
        const Pulse(
          color: Colors.purple,
          child: SizedBox(width: 20, height: 20),
        ),
      ),
    );
    // Would time out if it ran forever.
    await tester.pumpAndSettle();
  });

  testWidgets('Loading placeholders show while content loads', (tester) async {
    await tester.pumpWidget(
      app(const SkeletonList(label: 'Loading your chats')),
    );
    expect(find.byKey(const ValueKey('skeleton-list')), findsOneWidget);
    expect(find.bySemanticsLabel('Loading your chats'), findsOneWidget);
  });

  testWidgets('A headline reveals word by word and reads as one sentence', (
    tester,
  ) async {
    var text = 'What We Do';
    late StateSetter update;
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return WordReveal(text);
          },
        ),
      ),
    );
    expect(find.text('What We Do'), findsOneWidget);
    expect(find.byType(RichText), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('What We Do'), findsOneWidget);
    update(() => text = 'Welcome back');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('Packages stack up while scrolling and can still be tapped', (
    tester,
  ) async {
    var tapped = -1;
    await tester.pumpWidget(
      app(
        ListView(
          children: [
            const SizedBox(height: 300),
            StickyStack(
              stickAt: 0,
              children: [
                for (var i = 0; i < 3; i++)
                  GestureDetector(
                    onTap: () => tapped = i,
                    child: SizedBox(height: 120, child: Text('Package $i')),
                  ),
              ],
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(find.text('Package 0')).dy;
    await tester.drag(find.byType(ListView), const Offset(0, -380));
    await tester.pumpAndSettle();
    // Package 0 stopped at the top instead of scrolling away.
    expect(tester.getTopLeft(find.text('Package 0')).dy, greaterThan(-10));
    expect(first, greaterThan(250));
    await tester.tap(find.text('Package 1'));
    expect(tapped, 1);
  });

  testWidgets('Rows are fully in place once the page stops at its end', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        ListView(
          children: [
            for (var i = 0; i < 4; i++)
              SizedBox(height: 120, child: ScrollReveal(child: Text('Row $i'))),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final render = tester.renderObject<RenderScrollEffect>(
      find.byType(ScrollEffect).last,
    );
    expect(render.debugNeedsPaint, isFalse);
    expect(tester.getTopLeft(find.text('Row 3')).dy, 360);
  });

  testWidgets('A page opened from a card grows out of it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        builder: (context, child) => TapOrigin.tracker(child!),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (card) => GestureDetector(
                onTap: () => pushExpanded<void>(
                  card,
                  (_) => const Scaffold(body: Text('Opened')),
                ),
                child: const SizedBox(
                  width: 200,
                  height: 120,
                  child: Text('Card'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Card'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // Part way: the new page is still inside a rounded box, not full screen.
    expect(find.byType(ClipRRect), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Opened'), findsOneWidget);
    Navigator.of(tester.element(find.text('Opened'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Card'), findsOneWidget);
  });
}
