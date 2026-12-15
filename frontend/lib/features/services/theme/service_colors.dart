import 'package:flutter/material.dart';

/// Extra colours used only by the Service screens. Shared colours come from
/// ClicksoneColors in lib/app/theme.dart.
abstract final class ServiceColors {
  static const cardDark = Color(0xFF16122C);
  static const canvas = Color(0xFFF8F7FC);
  static const tagBackground = Color(0xFFE6E0FF);
  static const popularBadge = Color(0xFFFFD54A);
  static const popularPrice = Color(0xFFFFCE3D);
  static const rating = Color(0xFFFFC233);
}

/// Dark text used on light buttons (mint, gold, cyan...).
const _darkOnLight = Color(0xFF151126);

/// The text colour for a button filled with [background]: white, like the
/// design, unless the colour is so light that white cannot be read (mint,
/// gold, cyan, green, light orange); those get dark text.
Color readableOn(Color background) {
  final whiteContrast = 1.05 / (background.computeLuminance() + 0.05);
  return whiteContrast >= 2.7 ? Colors.white : _darkOnLight;
}
