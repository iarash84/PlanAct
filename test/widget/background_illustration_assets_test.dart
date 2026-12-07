import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final background in [
    AppBackground.mistyMountains,
    AppBackground.silkDunes,
    AppBackground.indigoGarden,
    AppBackground.quietDawn,
  ]) {
    test(
      'bundled illustration preserves original resolution: ${background.name}',
      () async {
        final bytes = await rootBundle.load(background.assetPath!);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            expect(
              frame.image.width,
              background == AppBackground.mistyMountains ||
                      background == AppBackground.silkDunes
                  ? 940
                  : 941,
            );
            expect(frame.image.height, 1672);
            expect(codec.frameCount, 1);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      },
    );
  }
}
