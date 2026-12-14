# Colorocket

High-performance, cross-platform SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing.

## What It Does

Every SDK exposes a unified `Colorocket` client with 6 modules:

| Module | Capabilities |
|---|---|
| **`color`** | ICC profile inspection, RGBA color transforms with Black Point Compensation (BPC), reverse CMY-to-sRGB proofing |
| **`image`** | Alpha white blending, RGB-to-CMYK/CMY/monochrome channel splitting, vertical line beautification, N-up canvas layout, EXIF orientation |
| **`halftone`** | 7 dithering algorithms (full-frame & streaming strip), 1-bit MSB packing & unpacking |
| **`codec`** | ITU-T T.82 (JBIG-1) band encode/decode, LZO1X compress/decompress |
| **`sublimation`** | Dye-sublimation Y/M/C/K/O/S/W ribbon plane encoding |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (fit, sharpen, ICC, LUT linearization, thermal history) & reverse preview |

## Supported Languages

| Language | Package | Install |
|---|---|---|
| **Dart / Flutter** | [`colorocket`](https://pub.dev/packages/colorocket) | `dart pub add colorocket` |
| **TypeScript / JavaScript** | [`colorocket`](https://www.npmjs.com/package/colorocket) | `npm install colorocket` |
| **Python** | [`colorocket`](https://pypi.org/project/colorocket/) | `pip install colorocket` |
| **Rust** | [`colorocket`](https://crates.io/crates/colorocket) | `cargo add colorocket` |
| **.NET / C#** | [`Colorocket`](https://www.nuget.org/packages/Colorocket) | `dotnet add package Colorocket` |
| **JVM / Kotlin** | [`com.prtmax:colorocket`](https://github.com/prtmax/colorocket/packages) | GitHub Packages Maven |
| **Go** | `github.com/prtmax/colorocket/go` | `go get github.com/prtmax/colorocket/go@v2.0.3` |
| **Swift** | Swift Package Manager | `.package(url: "https://github.com/prtmax/colorocket.git", from: "2.0.3")` |
| **C / C++** | [`c/`](c/) | CMake (`COLOROCKET_FETCH_PREBUILT=ON`) |

## Supported Platforms

| Platform | Architectures |
|---|---|
| **Linux** | `x86_64`, `aarch64`, `armv7` |
| **Windows** | `x86_64`, `x86`, `aarch64` |
| **macOS** | Universal (`arm64` + `x86_64`) |
| **iOS** | Device (`arm64`) & Simulator (`arm64`, `x86_64`) |
| **Android** | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` (16 KB page-aligned) |
| **HarmonyOS / OpenHarmony** | `arm64-v8a`, `x86_64` |
| **Web (WASM)** | Browser, Node.js, Edge (`wasm32`) |

## Quick Start

### Dart / Flutter

```dart
import 'package:colorocket/colorocket.dart';

final sdk = Colorocket.open();
final dithered = await sdk.halftone.dither(
  algorithm: DitherAlgorithm.floydSteinberg,
  input: grayBytes,
  width: width,
  height: height,
  channels: 1,
);
final packed = sdk.halftone.packBitsMsbSync(
  channelIn: dithered,
  width: width,
  rows: height,
);
final jbig = sdk.codec.t82EncodeBandSync(
  packedBits: packed.packedBits,
  alignedWidth: packed.alignedWidth,
  rows: packed.rows,
);
```

### TypeScript / JavaScript (Node.js & Browser)

```ts
import { Colorocket, DitherAlgorithm } from "colorocket";

const sdk = await Colorocket.init();
const dithered = sdk.halftone.dither(DitherAlgorithm.FloydSteinberg, grayBytes, width, height, 1);
const packed = sdk.halftone.packBitsMsb(dithered, width, height);
const jbig = sdk.codec.t82EncodeBand(packed.packedBits, packed.alignedWidth, packed.rows);
```

### Python

```python
from colorocket import Colorocket, DitherAlgorithm, T82Options

sdk = Colorocket.open()
dithered = sdk.halftone.dither(DitherAlgorithm.FLOYD_STEINBERG, gray, w, h)
plane = sdk.halftone.pack_bits_msb(dithered, w, h)
jbig = sdk.codec.t82_encode_band(plane.packed_bits, plane.aligned_width, plane.rows, options=T82Options.DEFAULT)
```

### Rust

```rust
use colorocket::{Colorocket, Config, DitherAlgorithm, T82Options};

let sdk = Colorocket::open(Config::default())?;
let dithered = sdk.halftone().dither(DitherAlgorithm::FloydSteinberg, &gray, w, h, 1, 128)?;
let plane = sdk.halftone().pack_bits_msb(&dithered, w, h, 128)?;
let jbig = sdk.codec().t82_encode_band(&plane.packed_bits, plane.aligned_width, plane.rows, T82Options::DEFAULT)?;
```

### Go

```go
lib, err := colorocket.Open(colorocket.Config{})
if err != nil {
    log.Fatal(err)
}
defer lib.Close()

plane, err := lib.Halftone.PackBitsMsb(binary, w, h, 128)
jbig, err := lib.Codec.T82EncodeBand(plane.PackedBits, plane.AlignedWidth, plane.Rows, colorocket.T82Default)
```

### Swift

```swift
dependencies: [
    .package(url: "https://github.com/prtmax/colorocket.git", from: "2.0.3")
]
```

## Configuration

- **ICC Engine Variant** (`COLOROCKET_VARIANT`): `moxcms` (default), `lcms2`, or `dual` (runtime-selectable).
- **Custom Download Mirror** (`COLOROCKET_REGISTRY`): override the default release download URL when deploying behind a private mirror or CDN.

## Documentation

- [Integration Guide](docs/README.md)
- [Data Contract](docs/01-data-contract.md)
- [Mobile Integration (iOS / Android)](docs/02-mobile-app.md)
- [Desktop / Server Integration](docs/03-pc-integration.md)
- [C API Reference](docs/04-c-api-reference.md)

## License

The SDK source code in this repository is licensed under the [MIT License](LICENSE). Prebuilt runtime binaries distributed with releases are provided for use with the Colorocket SDK and are not open-sourced. Third-party notices are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
