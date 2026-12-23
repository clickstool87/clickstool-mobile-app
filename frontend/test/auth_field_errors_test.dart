import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/shared/widgets/auth_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('A field error goes when the field is tapped, and comes back '
      'only when the form is checked again', (tester) async {
    final form = GlobalKey<FormState>();
    final email = TextEditingController();
    final password = TextEditingController();
    var edits = 0;
    String? required(String? value) =>
        (value ?? '').isEmpty ? 'This is required' : null;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Scaffold(
          body: Form(
            key: form,
            child: Column(
              children: [
                AuthField(
                  key: const ValueKey('email'),
                  controller: email,
                  hintText: 'Email',
                  validator: required,
                  onEdit: () => edits++,
                ),
                AuthField(
                  key: const ValueKey('password'),
                  controller: password,
                  hintText: 'Password',
                  validator: required,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    form.currentState!.validate();
    await tester.pump();
    expect(find.text('This is required'), findsNWidgets(2));

    // Tapping the email field clears only its error.
    await tester.tap(find.byKey(const ValueKey('email')));
    await tester.pump();
    expect(find.text('This is required'), findsOneWidget);
    expect(edits, greaterThan(0));

    // Typing in the password field clears its error too.
    await tester.enterText(find.byKey(const ValueKey('password')), 'x');
    await tester.pump();
    expect(find.text('This is required'), findsNothing);

    // Pressing the button again checks everything: email is still empty.
    form.currentState!.validate();
    await tester.pump();
    expect(find.text('This is required'), findsOneWidget);
  });
}
