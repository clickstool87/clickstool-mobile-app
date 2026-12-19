import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/core/icons/app_icons.dart';
import 'package:clicksone_app/core/theme/dark_mode.dart';
import 'package:clicksone_app/features/messages/data/messages_repository.dart';
import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/messages/screens/notifications_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';

Widget app(Widget home, {ThemeMode mode = ThemeMode.light}) => ThemedApp(
  controller: ThemeController(initialMode: mode),
  builder: (theme, darkTheme, themeMode) => MaterialApp(
    theme: theme,
    darkTheme: darkTheme,
    themeMode: themeMode,
    home: home,
  ),
);

void main() {
  testWidgets('Chat shows the thread and sends a new message', (tester) async {
    await tester.pumpWidget(
      app(ConversationDetailScreen(conversation: demoConversations.first)),
    );

    expect(find.text('Clicks Team'), findsOneWidget);
    expect(
      find.text('Your latest project update is ready to review.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'Can I see the second draft?',
    );
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pumpAndSettle();

    expect(find.text('Can I see the second draft?'), findsOneWidget);
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('chat-input')),
    );
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('Bell badge counts unread and Notifications marks them read', (
    tester,
  ) async {
    final notifications = NotificationsController();
    await tester.pumpWidget(
      app(MessagesInboxScreen(notifications: notifications)),
    );
    // One "3" on the bell, one on the Clicks Team row.
    expect(find.text('3'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('3 unread'), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(3));

    await tester.tap(find.byKey(const ValueKey('notification-progress-1')));
    await tester.pump();
    expect(find.text('2 unread'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pump();
    expect(find.text('You are all caught up'), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-dot')), findsNothing);

    // Back on Messages the bell badge is gone; the row's count stays.
    await tester.tap(find.byIcon(AppIcons.back));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('A message notification opens the chat', (tester) async {
    await tester.pumpWidget(
      app(NotificationsScreen(controller: NotificationsController())),
    );
    await tester.tap(find.byKey(const ValueKey('notification-message-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationDetailScreen), findsOneWidget);
  });

  testWidgets('Chat and Notifications follow dark mode', (tester) async {
    await tester.pumpWidget(
      app(
        ConversationDetailScreen(conversation: demoConversations.first),
        mode: ThemeMode.dark,
      ),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.dark.background,
    );

    await tester.pumpWidget(
      app(
        NotificationsScreen(controller: NotificationsController()),
        mode: ThemeMode.dark,
      ),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.dark.background,
    );
  });

  test('User id is read from the sign-in token', () {
    // Header and signature are not checked; payload is {"sub":"7"}.
    const token = 'x.eyJzdWIiOiI3In0.y';
    expect(userIdFromToken(token), '7');
    expect(userIdFromToken('not-a-token'), isNull);
  });

  test('Profile services get real icons instead of symbols', () {
    expect(profileServiceIcon('Logo & Brand Identity'), AppIcons.branding);
    expect(profileServiceIcon('Web Design & Dev'), AppIcons.website);
    expect(profileServiceIcon('Social Media Design'), AppIcons.socialMedia);
    expect(profileServiceIcon('Video Editing'), AppIcons.video);
  });

  test('API times without a zone are read as UTC', () {
    final local = parseApiTime('2026-12-16 11:09:32');
    expect(local.toUtc(), DateTime.utc(2026, 12, 16, 11, 9, 32));
    expect(
      parseApiTime('2026-12-16T11:09:32Z').toUtc(),
      DateTime.utc(2026, 12, 16, 11, 9, 32),
    );
    expect(
      parseApiTime('2026-12-16T16:09:32+05:00').toUtc(),
      DateTime.utc(2026, 12, 16, 11, 9, 32),
    );
  });

  testWidgets('Inbox shows a new order chat without reopening the app', (
    tester,
  ) async {
    final chats = _LiveChats();
    await tester.pumpWidget(app(MessagesInboxScreen(repository: chats)));
    await tester.pumpAndSettle();
    expect(find.text('UI/UX Design: Standard'), findsNothing);

    // Placing an order adds its chat in Firestore.
    chats.items.add(
      const Conversation(
        id: 'order-chat',
        name: 'UI/UX Design: Standard',
        preview: 'New order: UI/UX Design',
        timestamp: '10:57 AM',
        unreadCount: 0,
        avatarLabel: 'C',
        isDemo: false,
      ),
    );
    chats.changed.add(null);
    await tester.pumpAndSettle();

    expect(find.text('UI/UX Design: Standard'), findsOneWidget);
    await chats.changed.close();
  });
}

class _LiveChats implements MessagesRepository {
  final items = <Conversation>[];
  final changed = StreamController<void>.broadcast();

  @override
  String? get userId => 'u1';

  @override
  Future<List<Conversation>> list({String search = ''}) async => [...items];

  @override
  Future<ConversationDetail> detail(String id) => throw UnimplementedError();

  @override
  Future<Message> send(String id, String body) => throw UnimplementedError();

  @override
  Stream<void> get changes => changed.stream;

  @override
  Stream<void> conversationChanges(String id) => const Stream.empty();
}
