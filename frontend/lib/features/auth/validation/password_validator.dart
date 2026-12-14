String? validatePasswordPolicy(String? value) {
  final password = value ?? '';
  final missing = <String>[];
  if (password.length < 8) missing.add('at least 8 characters');
  if (!RegExp(r'[a-z]').hasMatch(password)) missing.add('one lowercase letter');
  if (!RegExp(r'[A-Z]').hasMatch(password)) missing.add('one uppercase letter');
  if (!RegExp(r'\d').hasMatch(password)) missing.add('one digit');
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
    missing.add('one special character');
  }
  if (missing.isEmpty) return null;
  return 'Password needs ${missing.join(', ')}';
}
