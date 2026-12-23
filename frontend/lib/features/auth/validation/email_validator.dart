/// Email checks for the auth screens.
///
/// [strict] (Sign Up) also rejects addresses that are well formed but can't
/// be real: too short before the @ (a@gmail.com), a Gmail name shorter than
/// Gmail allows (abc@gmail.com), or a common typo (gmial.com). Sign In and
/// Forgot Password only check the format, so older accounts still work.
String? validateEmailAddress(String? value, {bool strict = false}) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Email is required';
  if (email.contains(RegExp(r'\s'))) return 'Email cannot contain spaces';
  final at = email.indexOf('@');
  if (at < 0 || at != email.lastIndexOf('@')) {
    return 'Enter a valid email address';
  }
  final local = email.substring(0, at);
  final domain = email.substring(at + 1).toLowerCase();
  if (local.isEmpty || domain.isEmpty) return 'Enter a valid email address';

  final localOk =
      RegExp(r"^[A-Za-z0-9._%+'-]+$").hasMatch(local) &&
      !local.startsWith('.') &&
      !local.endsWith('.') &&
      !local.contains('..') &&
      local.length <= 64;
  final domainOk = RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$',
  ).hasMatch(domain);
  if (!localOk || !domainOk) return 'Enter a valid email address';
  if (!strict) return null;

  final suggestion = _typos[domain];
  if (suggestion != null) return 'Did you mean $local@$suggestion?';
  if (local.length < 3) {
    return 'Enter at least 3 characters before the @';
  }
  if (domain == 'gmail.com' || domain == 'googlemail.com') {
    // Gmail names are 6 to 30 letters, numbers and dots.
    final letters = local.replaceAll('.', '');
    if (!RegExp(r'^[A-Za-z0-9.]+$').hasMatch(local) ||
        letters.length < 6 ||
        letters.length > 30) {
      return 'Gmail needs 6 to 30 characters before the @';
    }
  }
  return null;
}

const _typos = {
  'gmial.com': 'gmail.com',
  'gmal.com': 'gmail.com',
  'gmai.com': 'gmail.com',
  'gamil.com': 'gmail.com',
  'gnail.com': 'gmail.com',
  'gmail.co': 'gmail.com',
  'gmail.cm': 'gmail.com',
  'gmail.con': 'gmail.com',
  'gmail.om': 'gmail.com',
  'yaho.com': 'yahoo.com',
  'yahooo.com': 'yahoo.com',
  'yahoo.co': 'yahoo.com',
  'yahoo.con': 'yahoo.com',
  'hotmial.com': 'hotmail.com',
  'hotmal.com': 'hotmail.com',
  'hotmail.co': 'hotmail.com',
  'hotmail.con': 'hotmail.com',
  'outlok.com': 'outlook.com',
  'outlook.co': 'outlook.com',
  'outlook.con': 'outlook.com',
  'iclod.com': 'icloud.com',
  'icloud.co': 'icloud.com',
};
