import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/auth/screens/sign_in_screen.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppThemes.light, home: screen));
  await tester.pumpAndSettle();
}

bool hasFocus(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

void main() {
  testWidgets('A tap outside a field closes the keyboard', (tester) async {
    await show(tester, const SignInScreen());
    final email = find.byType(TextFormField).first;
    await tester.tap(email);
    await tester.pump();
    expect(hasFocus(tester, email), isTrue);

    // Tap the header, away from every field.
    await tester.tapAt(const Offset(200, 120));
    await tester.pump();
    expect(hasFocus(tester, email), isFalse);
  });

  testWidgets('Sending in the chat keeps the keyboard open', (tester) async {
    await show(
      tester,
      ConversationDetailScreen(conversation: demoConversations.first),
    );
    final input = find.byKey(const ValueKey('chat-input'));
    await tester.tap(input);
    await tester.enterText(input, 'Hello');
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pump();
    expect(hasFocus(tester, input), isTrue);

    // A tap on the messages closes it.
    await tester.tapAt(const Offset(200, 400));
    await tester.pump();
    expect(hasFocus(tester, input), isFalse);
  });
}
