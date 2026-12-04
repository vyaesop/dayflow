// Regenerates the web (PWA) and Android launcher icons from the Dayflow mark
// (lib/ui/widgets/df_logo.dart). Run from apps/mobile:
//
//   flutter test tool/generate_icons.dart
//
// To use other artwork, change DfLogoMark (or replace the PNGs listed in
// docs/architecture/offline.md#icons by hand, keeping their sizes).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dayflow/ui/widgets/df_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _background = Color(0xFFFFFFFF);

void main() {
  testWidgets('generate icons', (tester) async {
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    final painter = (const DfLogoMark().build(context) as CustomPaint).painter!;

    /// [inset]: fraction of the canvas left around the mark on each side.
    /// [rounded]: corner radius as a fraction (0 = full bleed square).
    Future<void> render(String path, int size, {double inset = 0.14, double rounded = 0.22, bool transparent = false}) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final s = size.toDouble();
      if (!transparent) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s, s), Radius.circular(s * rounded)),
          Paint()..color = _background,
        );
      }
      final markSize = s * (1 - 2 * inset);
      canvas.translate(s * inset, s * inset);
      painter.paint(canvas, Size.square(markSize));
      final image = await recorder.endRecording().toImage(size, size);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(path)..createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
    }

    await tester.runAsync(() async {
      // Web / PWA. Maskable icons keep the mark inside the 80% safe circle.
      await render('web/favicon.png', 32, inset: 0.06, rounded: 0.2);
      await render('web/icons/Icon-192.png', 192);
      await render('web/icons/Icon-512.png', 512);
      await render('web/icons/Icon-maskable-192.png', 192, inset: 0.24, rounded: 0);
      await render('web/icons/Icon-maskable-512.png', 512, inset: 0.24, rounded: 0);
      // Android legacy launcher icons (48dp) and the adaptive foreground (108dp,
      // mark inside the 66dp safe zone), plus the splash mark.
      const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
      for (final MapEntry(key: d, value: f) in densities.entries) {
        await render('android/app/src/main/res/mipmap-$d/ic_launcher.png', (48 * f).round());
        await render('android/app/src/main/res/mipmap-$d/ic_launcher_foreground.png', (108 * f).round(),
            inset: 0.3, transparent: true);
        await render('android/app/src/main/res/drawable-$d/splash_mark.png', (96 * f).round(), inset: 0, transparent: true);
      }
    });
  });
}
