import 'dart:typed_data';

/// Saves [bytes] as a download. Only the web dashboard downloads; the
/// phone app shares instead.
Future<void> downloadBytes(Uint8List bytes, String name, String mime) =>
    throw UnsupportedError('Downloads are only used on the web.');
