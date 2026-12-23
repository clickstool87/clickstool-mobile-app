// ClicksOne app addition for the Apex island (version 2): the licences that
// docs/CREDITS.md in Umar's ClicksOne_Apex_Home_v2 package asks the app to
// show on its licences screen.

import 'package:flutter/foundation.dart';

/// Adds the island's third-party licences to Flutter's licences screen.
void registerApexLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks([
      'three.js (Apex island)',
    ], _threeJs);
    yield const LicenseEntryWithLineBreaks([
      'Apex island credits',
    ], _islandCredits);
  });
}

const _threeJs = '''The MIT License

Copyright © 2010-2021 three.js authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.''';

const _islandCredits =
    '''Some activity motions were built from the CMU Graphics Lab Motion Capture Database.

Motions: Adobe Mixamo animations.

Moss, soil and bark textures: ambientCG (CC0).''';
