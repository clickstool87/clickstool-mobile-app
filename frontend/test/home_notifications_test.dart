import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/core/theme/dark_mode.dart';
import 'package:clicksone_app/features/home/screens/home_screen.dart';
import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/messages/screens/notifications_screen.dart';
import 'package:clicksone_app/features/messages/widgets/notification_bell.dart';

void main() {
  testWidgets('Home bell shows the unread badge and opens Notifications', (
    tester,
  ) async {
    final notifications = NotificationsController();
    await tester.pumpWidget(
      ThemedApp(
        controller: ThemeController(initialMode: ThemeMode.light),
        builder: (theme, darkTheme, mode) => MaterialApp(
          theme: theme,
          darkTheme: darkTheme,
          themeMode: mode,
          home: Scaffold(
            body: Center(child: NotificationBell(controller: notifications)),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('notification-badge')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(
      find.byKey(const ValueKey('notifications-demo-label')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('notification-progress-1')));
    await tester.pump();
    expect(find.text('2 unread'), findsOneWidget);
  });

  testWidgets('Home screen uses the shared bell', (tester) async {
    await tester.pumpWidget(
      ThemedApp(
        controller: ThemeController(initialMode: ThemeMode.dark),
        builder: (theme, darkTheme, mode) => MaterialApp(
          theme: theme,
          darkTheme: darkTheme,
          themeMode: mode,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NotificationBell), findsOneWidget);
  });
}
