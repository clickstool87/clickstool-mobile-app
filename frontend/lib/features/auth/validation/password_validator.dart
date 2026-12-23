class PasswordPolicyResult {
  const PasswordPolicyResult({
    required this.lengthOk,
    required this.uppercaseOk,
    required this.lowercaseOk,
    required this.numberOk,
    required this.specialOk,
  });

  final bool lengthOk;
  final bool uppercaseOk;
  final bool lowercaseOk;
  final bool numberOk;
  final bool specialOk;

  int get passedCount => [
    lengthOk,
    uppercaseOk,
    lowercaseOk,
    numberOk,
    specialOk,
  ].where((passed) => passed).length;

  bool get isValid => passedCount == 5;

  String get strength {
    if (passedCount == 5) return 'Strong';
    if (passedCount >= 3) return 'Medium';
    return 'Weak';
  }

  List<String> get missing {
    final result = <String>[];
    if (!lengthOk) result.add('at least 8 characters');
    if (!uppercaseOk) result.add('one uppercase letter');
    if (!lowercaseOk) result.add('one lowercase letter');
    if (!numberOk) result.add('one number');
    if (!specialOk) result.add('one special character');
    return result;
  }
}

PasswordPolicyResult passwordPolicy(String? value) {
  final password = value ?? '';
  return PasswordPolicyResult(
    lengthOk: password.length >= 8,
    uppercaseOk: RegExp(r'[A-Z]').hasMatch(password),
    lowercaseOk: RegExp(r'[a-z]').hasMatch(password),
    numberOk: RegExp(r'\d').hasMatch(password),
    specialOk: RegExp(r'[^A-Za-z0-9]').hasMatch(password),
  );
}

String? validatePasswordPolicy(String? value) {
  final policy = passwordPolicy(value);
  if (policy.isValid) return null;
  return 'Password needs ${policy.missing.join(', ')}';
}
