import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _infoPlist = 'ios/Runner/Info.plist';

/// The text of a string key in the plist, or null if the key is missing.
String? _stringValue(String plist, String key) {
  final match = RegExp(
    '<key>$key</key>\\s*<string>([^<]*)</string>',
  ).firstMatch(plist);
  return match?.group(1)?.trim();
}

void main() {
  // The image_picker plugin references the photo library, and App Store
  // Connect rejects (ITMS-90683) an upload whose Info.plist has no purpose
  // string for it, whether or not a given screen reaches that code.
  group('iOS Info.plist purpose strings', () {
    late String plist;

    setUpAll(() => plist = File(_infoPlist).readAsStringSync());

    test('explains why the app reads the photo library', () {
      final purpose = _stringValue(plist, 'NSPhotoLibraryUsageDescription');

      expect(purpose, isNotNull, reason: 'NSPhotoLibraryUsageDescription');
      expect(purpose!.length, greaterThan(20));
    });
  });
}
