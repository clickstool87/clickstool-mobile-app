import 'package:flutter/widgets.dart';

/// Closes the keyboard. Text fields use it as `onTapOutside`, so tapping
/// anywhere else on the screen puts the keyboard away.
void dismissKeyboard([PointerDownEvent? _]) =>
    FocusManager.instance.primaryFocus?.unfocus();
