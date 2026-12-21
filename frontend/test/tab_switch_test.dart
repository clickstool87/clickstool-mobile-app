import 'package:clicksone_app/app/app_shell.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:clicksone_app/shared/widgets/app_bottom_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Switching tabs slides once and keeps each tab as it was (no replay)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: MainShell(initialIndex: 2)),
      );
      await tester.pumpAndSettle();
      final messages = tester.state(
        find.byType(MessagesInboxScreen, skipOffstage: false),
      );

      await tester.tap(find.byKey(const ValueKey('nav-profile')));
      await tester.pumpAndSettle();
      final profile = tester.state(
        find.byType(ProfileScreen, skipOffstage: false),
      );

      await tester.tap(find.byKey(const ValueKey('nav-messages')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-profile')));
      await tester.pumpAndSettle();

      // The very same screens: nothing was rebuilt from scratch.
      expect(
        tester.state(find.byType(MessagesInboxScreen, skipOffstage: false)),
        same(messages),
      );
      expect(
        tester.state(find.byType(ProfileScreen, skipOffstage: false)),
        same(profile),
      );
    },
  );

  testWidgets('The Messages tab shows how many messages are unread', (
    tester,
  ) async {
    Widget bar(int unread) => MaterialApp(
      home: Scaffold(
        bottomNavigationBar: AppBottomNavigation(
          currentIndex: 0,
          messagesUnread: unread,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(bar(0));
    expect(find.text('0'), findsNothing);
    await tester.pumpWidget(bar(2));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nav-badge-messages')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(bar(14));
    expect(find.text('9+'), findsOneWidget);
  });
}
