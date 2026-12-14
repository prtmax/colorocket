# Colorful Dart / Flutter SDK (v2.0.0)

First-class Dart and Flutter bindings for the Colorful v2.0.0 print color, image processing, halftoning, compression codec, dye-sublimation, and thermal `rgb2cmy` engine.

- **Native (`dart:ffi`)**: Supports Linux, macOS, Windows, Android, and iOS with both synchronous (`*Sync`) and non-blocking `Isolate.run`-backed asynchronous (`Future<...>`) APIs.
- **Web (`dart:js_interop`)**: Bridges directly to `colorful_wasm.wasm` (pure-Rust `moxcms`).
- **Registry Resolution**: Supports `COLORFUL_REGISTRY` (default `https://github.com/prtmax/colorful/releases/download`), `COLORFUL_LIB_PATH`, `COLORFUL_LIB_DIR`, and `variant` (`moxcms` / `lcms2` / `dual`).

## Quick Start

```dart
import 'dart:typed_data';
import 'package:colorful/colorful.dart';

Future<void> main() async {
  final colorful = Colorful.open();

  // 1. General image processing
  final rgba = Uint8List.fromList([255, 0, 0, 128]);
  final rgb = await colorful.image.rgbaToRgbWhite(rgba, 1);

  // 2. Halftoning & 1-bit MSB packing
  final dithered = await colorful.halftone.dither(
    algorithm: DitherAlgorithm.floydSteinberg,
    input: Uint8List.fromList(List.filled(64, 128)),
    width: 8,
    height: 8,
    channels: 1,
  );
  final packed = await colorful.halftone.packBitsMsb(
    channelIn: dithered,
    width: 8,
    rows: 8,
  );

  // 3. T.82 (JBIG-1) band roundtrip
  final encoded = await colorful.codec.t82EncodeBand(
    packedBits: packed.packedBits,
    alignedWidth: packed.alignedWidth,
    rows: packed.rows,
  );
  final decoded = await colorful.codec.t82DecodeBand(
    jbigPayload: encoded,
    alignedWidth: packed.alignedWidth,
    rows: packed.rows,
  );

  // 4. Isolated thermal rgb2cmy engine
  final engine = colorful.thermal.createEngine(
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
