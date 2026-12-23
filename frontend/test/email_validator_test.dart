import 'package:clicksone_app/features/auth/validation/email_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? strict(String email) => validateEmailAddress(email, strict: true);

  test('Sign Up accepts real-looking addresses', () {
    for (final email in [
      'zainab.abbas@gmail.com',
      'zainababbas72313@gmail.com',
      'ali@company.com',
      'first.last+work@outlook.com',
      'sara@mail.co.uk',
    ]) {
      expect(strict(email), isNull, reason: email);
    }
  });

  test('Sign Up rejects addresses that cannot be real', () {
    expect(strict(''), 'Email is required');
    expect(strict('a@gmail.com'), contains('at least 3 characters'));
    expect(strict('abc@gmail.com'), contains('Gmail needs 6 to 30'));
    expect(strict('ab@company.com'), contains('at least 3 characters'));
    expect(strict('zainab@gmial.com'), 'Did you mean zainab@gmail.com?');
    expect(strict('zainab@gmail'), 'Enter a valid email address');
    expect(strict('zainab@gmail.c'), 'Enter a valid email address');
    expect(strict('zainab@@gmail.com'), 'Enter a valid email address');
    expect(strict('zai..nab@gmail.com'), 'Enter a valid email address');
    expect(strict('.zainab@gmail.com'), 'Enter a valid email address');
    expect(strict('zainab abbas@gmail.com'), 'Email cannot contain spaces');
    expect(strict('zainab@-gmail.com'), 'Enter a valid email address');
  });

  test('Sign In only checks the format, so older accounts still work', () {
    expect(validateEmailAddress('ab@company.com'), isNull);
    expect(validateEmailAddress('abc@gmail.com'), isNull);
    expect(validateEmailAddress('abc@gmail'), 'Enter a valid email address');
  });
}
