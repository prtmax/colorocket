# Colorocket Dart / Flutter SDK

Cross-platform Dart and Flutter SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal `rgb2cmy` printing.

- **Platforms**: iOS, Android, macOS, Windows, Linux, HarmonyOS, and Web.
- **Sync & Async APIs**: Both synchronous (`*Sync`) and non-blocking `Future` methods backed by isolates.
- **Configurable**: Choose ICC engine (`moxcms`, `lcms2`, or `dual`) or custom mirror via `COLOROCKET_VARIANT` and `COLOROCKET_REGISTRY`.

## Install

```bash
dart pub add colorocket
```

## Quick Start

```dart
import 'dart:typed_data';
import 'package:colorocket/colorocket.dart';

Future<void> main() async {
  final colorocket = Colorocket.open();

  // Image processing
  final rgba = Uint8List.fromList([255, 0, 0, 128]);
  final rgb = await colorocket.image.rgbaToRgbWhite(rgba, 1);

  // Halftoning & 1-bit MSB packing
  final dithered = await colorocket.halftone.dither(
    algorithm: DitherAlgorithm.floydSteinberg,
    input: Uint8List.fromList(List.filled(64, 128)),
    width: 8,
    height: 8,
    channels: 1,
  );
  final packed = await colorocket.halftone.packBitsMsb(
    channelIn: dithered,
    width: 8,
    rows: 8,
  );

  // T.82 (JBIG-1) encode / decode
  final encoded = await colorocket.codec.t82EncodeBand(
    packedBits: packed.packedBits,
    alignedWidth: packed.alignedWidth,
    rows: packed.rows,
  );
  final decoded = await colorocket.codec.t82DecodeBand(
    jbigPayload: encoded,
    alignedWidth: packed.alignedWidth,
    rows: packed.rows,
  );

  // Thermal rgb2cmy pipeline
  final engine = colorocket.thermal.createEngine(
    options: const ThermalOptions(fitEnabled: false),
  );
  try {
    final out = await engine.run(rgb, 1, 1);
    final preview = await engine.preview(out);
    print('Preview method: ${preview.method}');
  } finally {
    engine.dispose();
  }
}
```
