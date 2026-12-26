// Compiles the whole package for the web, which must never reach `dart:ffi` or
// `dart:io` there:
//   flutter test --platform chrome test/web_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veneer/veneer.dart';

void main() {
  testWidgets('a photo from a path is a file, and a URL on the web', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NativeIconView(NativeIcon.imageFile('/tmp/kat.png'), size: 24)));
    final image = tester.widget<Image>(find.byType(Image)).image;
    expect(image, kIsWeb ? isA<NetworkImage>() : isA<FileImage>());
    tester.takeException();
  });

  test('the native layer is never used on the web', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(Veneer.isSupported, isFalse);
  });
}
