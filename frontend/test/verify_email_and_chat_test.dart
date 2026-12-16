import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/features/auth/data/auth_repository.dart';
import 'package:clicksone_app/features/auth/models/auth_session.dart';
import 'package:clicksone_app/features/auth/screens/verify_email_screen.dart';
import 'package:clicksone_app/features/messages/data/messages_repository.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/widgets/messages_header.dart';
import 'package:clicksone_app/shared/widgets/gradient_button.dart';

class FakeAuthRepository implements AuthRepository {
  final verified = <String>[];
  int resends = 0;

  @override
  Future<String> verifyEmail(String email, String code) async {
    if (code != '123456') {
      throw const ApiException('The code is invalid or has expired.');
    }
    verified.add(email);
    return 'Email verified. You can now sign in.';
  }

  @override
  Future<String> resendVerificationCode(String email) async {
    resends++;
    return 'sent';
  }

  @override
  Future<AuthSession> signIn(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<SignUpResult> signUp(String name, String email, String password) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> confirmPasswordReset(String token, String password) async {}
}

Widget _host(Widget child) => MaterialApp(home: child);

void main() {
  testWidgets('Verify Email shows the address and checks the code format', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(
      _host(VerifyEmailScreen(email: 'new@gmail.com', authRepository: repo)),
    );

    expect(find.text('new@gmail.com'), findsOneWidget);
    expect(find.text('Resend code in 60s'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '12');
    await tester.tap(find.widgetWithText(GradientButton, 'Verify'));
    await tester.pump();
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(repo.verified, isEmpty);
  });

  testWidgets('A wrong code shows the error and stays on the screen', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(
      _host(VerifyEmailScreen(email: 'new@gmail.com', authRepository: repo)),
    );
    await tester.enterText(find.byType(TextFormField), '999999');
    await tester.tap(find.widgetWithText(GradientButton, 'Verify'));
    await tester.pump();
    await tester.pump();
    expect(find.text('The code is invalid or has expired.'), findsWidgets);
    expect(find.text('Verify your email'), findsOneWidget);
  });

  testWidgets('A correct code returns to Sign In with the email filled in', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(
      _host(VerifyEmailScreen(email: 'new@gmail.com', authRepository: repo)),
    );
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.widgetWithText(GradientButton, 'Verify'));
    await tester.pumpAndSettle();

    expect(repo.verified, ['new@gmail.com']);
    expect(find.text('Welcome back'), findsOneWidget);
    final emailField = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );
    expect(emailField.controller!.text, 'new@gmail.com');
  });

  testWidgets('Resend is available when no code was just sent', (tester) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(
      _host(
        VerifyEmailScreen(
          email: 'new@gmail.com',
          authRepository: repo,
          codeJustSent: false,
        ),
      ),
    );
    await tester.tap(find.text('Resend code'));
    await tester.pump();
    await tester.pump();
    expect(repo.resends, 1);
    expect(find.text('Resend code in 60s'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('A failed code email says so and allows Resend at once', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(
      _host(
        VerifyEmailScreen(
          email: 'new@gmail.com',
          authRepository: repo,
          codeJustSent: false,
          notice: 'Account created, but the code email could not be sent.',
          noticeIsError: true,
        ),
      ),
    );
    expect(
      find.text('Account created, but the code email could not be sent.'),
      findsOneWidget,
    );
    expect(find.text('Resend code'), findsOneWidget);
  });

  testWidgets('The Clicks Team row has an orange avatar with a white C', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LetterAvatar(
              label: demoConversations.single.avatarLabel,
              color: demoConversations.single.isTeam
                  ? clicksTeamAvatarColor
                  : null,
            ),
          ),
        ),
      ),
    );
    expect(demoConversations.single.name, 'Clicks Team');
    expect(find.text('C'), findsOneWidget);
    final circle = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(LetterAvatar),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = circle.decoration! as BoxDecoration;
    expect(decoration.color, clicksTeamAvatarColor);
    expect(decoration.shape, BoxShape.circle);
    expect(tester.widget<Text>(find.text('C')).style!.color, Colors.white);
  });

  testWidgets('API team rows read their avatar label and kind', (tester) async {
    final row = Conversation.fromJson({
      'id': 1,
      'name': 'Clicks Team',
      'avatar_label': 'C',
      'kind': 'team',
      'preview': '',
      'unread_count': 0,
    });
    expect(row.avatarLabel, 'C');
    expect(row.isTeam, isTrue);
  });

  testWidgets('Assistant replies are labelled and sit on the left', (
    tester,
  ) async {
    // Token whose `sub` is user 1, so user 1's messages are "mine".
    final payload = base64Url
        .encode(utf8.encode('{"sub":"1"}'))
        .replaceAll('=', '');
    final token = 'h.$payload.s';
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'id': 7,
          'name': 'Clicks Team',
          'messages': [
            {
              'id': 1,
              'sender_id': 1,
              'sender_name': 'Ayesha Khan',
              'source': 'user',
              'body': 'Hello!',
              'created_at': '2026-12-14T10:00:00Z',
            },
            {
              'id': 2,
              'sender_id': 6,
              'sender_name': 'Clicksone Assistant',
              'source': 'assistant',
              'body': 'Hi, welcome to Clicksone!',
              'created_at': '2026-12-14T10:00:00Z',
            },
          ],
        }),
        200,
      );
    });
    final repository = ApiMessagesRepository(
      ApiClient(baseUrl: 'http://test', client: client),
      token,
    );
    await tester.pumpWidget(
      _host(
        ConversationDetailScreen(
          conversation: const Conversation(
            id: '7',
            name: 'Clicks Team',
            preview: '',
            timestamp: '',
            unreadCount: 0,
            avatarLabel: 'C',
            isDemo: false,
          ),
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clicksone Assistant'), findsOneWidget);
    final mine = tester.getCenter(find.text('Hello!')).dx;
    final reply = tester.getCenter(find.text('Hi, welcome to Clicksone!')).dx;
    expect(mine, greaterThan(reply));
  });
}
