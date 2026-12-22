# Colorocket for Dart & Flutter

High-performance Dart and Flutter SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing.

## What It Does

`Colorocket` exposes a single root handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color`** | ICC profile inspection (`probeProfile`), RGBA8 ICC color transforms with Black Point Compensation (`iccTransformRgba`), reverse CMY-to-sRGB proofing (`cmyToSrgbPreview`) |
| **`image`** | Alpha compositing onto white (`rgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`halftone`** | 7 dithering algorithms (full-frame `dither` & streaming strip `ditherStrip`), MSB-first 1-bit packing & unpacking (`packBitsMsb`, `unpackBitsMsb`) |
| **`codec`** | RGBA8 JPEG encoding (`encodeJpegRgba`), ITU-T T.82 (JBIG-1) band encode/decode (`t82EncodeBand`, `t82DecodeBand`), LZO1X compress/decompress (`lzo1xCompress`, `lzo1xDecompress`) |
| **`sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encodeYmc`, `encodeKPlane`, `encodeOPlane`, `encodeSPlane`, `encodeWPlane`) |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`createEngine`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Android** | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` | Native (`dart:ffi`) | Automatic Dart Native Assets (`hook/build.dart`), 16 KB page-aligned `.so`, sync + `Isolate.run` async APIs |
| **iOS** | `arm64` (Device), `arm64` / `x86_64` (Simulator) | Native (`dart:ffi`) | Automatic Dart Native Assets (`hook/build.dart`), auto-linked `.dylib`, sync + `Isolate.run` async APIs |
| **macOS** | `arm64`, `x86_64` (Universal) | Native (`dart:ffi`) | Automatic Dart Native Assets (`hook/build.dart`), sync + `Isolate.run` async APIs |
| **Windows** | `x86_64`, `x86`, `aarch64` | Native (`dart:ffi`) | Automatic Dart Native Assets (`hook/build.dart`), sync + `Isolate.run` async APIs |
| **Linux** | `x86_64`, `aarch64`, `armv7` | Native (`dart:ffi`) | Automatic Dart Native Assets (`hook/build.dart`), sync + `Isolate.run` async APIs |
| **HarmonyOS / OpenHarmony** | `arm64-v8a`, `x86_64` | Native (`dart:ffi`) | Pre-stage `.so` via `ohos/stage_ohos.mjs`, sync + `Isolate.run` async APIs |
| **Web (Flutter Web)** | `wasm32` (Browser) | WebAssembly (`dart:js_interop`) | Runs `colorocket_wasm.wasm` via `wasmModule` or `globalThis.colorocketWasm` |

> Every module offers both synchronous (`*Sync`) methods for zero-overhead calls and asynchronous `Future` methods that automatically offload work to a background isolate (`Isolate.run`) on native platforms to keep Flutter UI frames smooth.

## Installation

```bash
dart pub add colorocket
```

Or for Flutter projects:

```bash
flutter pub add colorocket
```

Requires Dart SDK `>=3.6.0 <4.0.0`. On native targets, `hook/build.dart` automatically downloads, SHA-256 verifies, caches, and bundles the platform native library.

## Usage

### Initialization

```dart
import 'dart:typed_data';
import 'package:colorocket/colorocket.dart';

// Auto-discovers the bundled/cached native library (or WASM on Web)
final sdk = Colorocket.open();
print('Colorocket native version: ${sdk.version}');
```

### 1. Color (`sdk.color`)

```dart
// Inspect an ICC profile
final info = sdk.color.probeProfileSync(dstIccBytes);
print('${info.description} (${info.colorspace}, ${info.channels}ch)');

// Transform RGBA8 pixels from sRGB (srcIcc: null) to dstIcc, preserving alpha
final transformed = await sdk.color.iccTransformRgba(
  dstIcc: dstIccBytes,
  rgbaIn: rgbaBytes,
  width: width,
  height: height,
  intent: IccIntent.perceptual,
  bpc: true,
);

// Reverse-transform planar CMY into sRGB RGB8 preview
final preview = await sdk.color.cmyToSrgbPreview(
  dstIcc: dstIccBytes,
  c: cPlane,
  m: mPlane,
  y: yPlane,
  width: width,
  height: height,
);
print('Preview method: ${preview.method}');
```

### 2. Image (`sdk.image`)

```dart
// Composite RGBA8 onto white background -> RGB8
final rgb = sdk.image.rgbaToRgbWhiteSync(rgbaBytes, width * height);

// Separate RGB8 into CMYK, CMY, or monochrome darkness
final cmyk = sdk.image.rgbToCmykPlanesSync(rgb, width, height);
final cmy = sdk.image.rgbToCmyPlanesSync(rgb, width, height);
final mono = sdk.image.rgbToMonoDarknessSync(rgb, width, height);

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
final beautified = sdk.image.verticalLineBeautifySync(rgbaBytes, width, height);

// Compute N-up print canvas layout
final geom = sdk.image.computeCanvasGeometrySync(
  const CanvasGeometryRequest(
    paperWidthMm: 210.0,
    paperHeightMm: 297.0,
    dpiX: 300,
    dpiY: 300,
    nup: 2,
  ),
);
print('Page: ${geom.pageWidthPx}x${geom.pageHeightPx}, slots: ${geom.slotRects.length}');

// Extract & apply EXIF orientation
final orientation = sdk.image.exifOrientationSync(jpegBytes);
final oriented = sdk.image.applyOrientationSync(rgb, width, height, orientation);
```

### 3. Halftone (`sdk.halftone`)

```dart
// Full-frame dithering (async on background isolate)
final dithered = await sdk.halftone.dither(
  algorithm: DitherAlgorithm.floydSteinberg,
  input: mono,
  width: width,
  height: height,
  channels: 1,
  threshold: 128,
);

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
final plane = sdk.halftone.packBitsMsbSync(
  channelIn: dithered,
  width: width,
  rows: height,
  threshold: 128,
);
final unpacked = sdk.halftone.unpackBitsMsbSync(plane, width);
```

### 4. Codec (`sdk.codec`)

JPEG encoding accepts `width * height * 4` tightly packed RGBA8 bytes and ignores alpha. Dimensions must be 1–65535 and quality must be 1–100. The default uses 4:4:4 chroma and optimized Huffman tables. Use `encodeJpegRgbaSync` for synchronous calls.

```dart
final jpeg = await sdk.codec.encodeJpegRgba(
  rgba: rgba,
  width: width,
  height: height,
  quality: 85,
  chroma: JpegChromaSubsampling.yuv420,
);
```

```dart
// ITU-T T.82 (JBIG-1) band encode & decode
final jbig = sdk.codec.t82EncodeBandSync(
  packedBits: plane.packedBits,
  alignedWidth: plane.alignedWidth,
  rows: plane.rows,
  options: T82Options.defaultOptions,
);
final decodedBits = sdk.codec.t82DecodeBandSync(
  jbigPayload: jbig,
  alignedWidth: plane.alignedWidth,
  rows: plane.rows,
);

// LZO1X compression & decompression
final compressed = sdk.codec.lzo1xCompressSync(rgb);
final restored = sdk.codec.lzo1xDecompressSync(compressed, rgb.length);
```

### 5. Sublimation (`sdk.sublimation`)

```dart
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
final ymc = sdk.sublimation.encodeYmcSync(rgbaBytes, width, height);

// Encode K, O, S, W ribbon planes
final kPlane = sdk.sublimation.encodeKPlaneSync(mono, width, height);
final spec = RibbonPlaneSpec(
  printSide: 0,
  width: width,
  height: height,
  ribbonType: 0,
  printMode: 0,
);
final oPlane = sdk.sublimation.encodeOPlaneSync(spec);
final sPlane = sdk.sublimation.encodeSPlaneSync(mono, spec);
final wPlane = sdk.sublimation.encodeWPlaneSync(mono, spec);
```

### 6. Thermal (`sdk.thermal`)

With Colorocket 2.2.0, pass UTF-8 LUT text as bytes (two or more rows of one
or three columns). Nonempty bytes override `lutFile` when the LUT is enabled.
Web uses typed arrays for ICC and LUT data. Supply bytes for local files.

```dart
final engine = sdk.thermal.createEngine(
  options: const ThermalOptions(
    fitEnabled: true,
    frameWidth: 640,
    frameHeight: 1024,
    sharpenEnabled: true,
    lutEnabled: true,
  ),
  srcIcc: srcIccBytes, // Omit for built-in sRGB.
  dstIcc: dstIccBytes,
  lutBytes: lutBytes,
  lutLabel: 'Calibration Pack',
);
try {
  final result = await engine.run(rgb, width, height);
  // Access individual output planes: result.plane(0), result.plane(1), result.plane(2)
  final proof = await engine.preview(result);
  print('Thermal output: ${result.width}x${result.height}, proof: ${proof.method}');
} finally {
  engine.dispose();
}
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `registry` | GitHub Releases | Custom mirror base URL for prebuilt binaries |
| `COLOROCKET_LIB_PATH` / `libraryPath` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |
| `COLOROCKET_LIB_DIR` | — | Directory containing prebuilt shared libraries |
| `COLOROCKET_CACHE_DIR` | OS cache dir | Local cache directory for downloaded artifacts |
| `COLOROCKET_OFFLINE` | `0` | Set to `1` or `true` to disable network downloads |

You can also pass `variant`, `registry`, or `libraryPath` directly to `Colorocket.open(...)` or configure build-time `user_defines` in `pubspec.yaml`.

## License

[MIT](LICENSE)
