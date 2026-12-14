# colorful

Multi-language SDK for **colorful v2.0** — a unified, high-performance print compute and thermal color engine exposing **6 isolated namespaces** (`color`, `image`, `halftone`, `codec`, `sublimation`, `thermal`) over a single prebuilt shared library (`libcolorful`) and WebAssembly module (`colorful_wasm.wasm`).

> This repository contains **only** the public multi-language SDK wrappers, C11 ABI header (`c/include/colorful/colorful.h` — 42 exported symbols), release manifests, and integration docs — there is **no** Rust/C++ engine source code and **no** build-from-source logic here. Prebuilt native libraries (`libcolorful.so`, `colorful.dll`, `libcolorful.dylib`, `Colorful.xcframework`, Android `.so`, HarmonyOS/OpenHarmony `.so`, and `colorful_wasm.wasm`) are published on [GitHub Releases](https://github.com/prtmax/colorful/releases).

## Unified 6-Namespace Architecture (v2.0)

Every SDK exposes a single `Colorful` root handle with 6 strictly isolated namespaces:

| Namespace | C ABI Prefix | Capabilities |
|---|---|---|
| **`color`** | `colorful_icc_*` | ICC profile probing, RGBA->RGBA proofing/color transforms, reverse CMY->sRGB preview |
| **`image`** | `colorful_img_*` | RGBA->RGB white blend, RGB->CMYK/CMY/mono plane splitting, vertical line beautify, N-up canvas geometry, EXIF orientation |
| **`halftone`** | `colorful_halftone_*` | 7 dithering algorithms (full-image & streaming strip), 1-bit MSB plane pack & reverse unpack |
| **`codec`** | `colorful_codec_*` | ITU-T T.82 (JBIG-1) band encode/decode, LZO1X compress/decompress |
| **`sublimation`** | `colorful_sublim_*` | Dye-sublimation Y/M/C/K/O/S/W ribbon plane encoders |
| **`thermal`** | `colorful_thermal_*` | Isolated proprietary `rgb2cmy` thermal pipeline (`fit -> sharpen -> ICC -> LUT -> 7-tap thermal history`) + reverse preview |

## Supported Languages & Platforms

| Language / Target | Directory | Mechanism | Platforms |
|---|---|---|---|
| **Dart / Flutter** | [`dart/`](dart/) | Native `dart:ffi` + `Isolate.run` (`*Sync` & `Future`); Web `colorful_wasm.wasm` | iOS, Android, macOS, Windows, Linux, Web |
| **Rust** | [`rust/`](rust/) | `libloading` runtime dynamic loader + `Registry` (`SHA256SUMS` + cache) | Linux, Windows, macOS |
| **Go** | [`go/`](go/) | **`purego`** (ZERO `cgo`!) runtime dynamic loading + `EnsureLibrary` | Linux, Windows, macOS |
| **Python** | [`python/`](python/) | Zero-dependency `ctypes` + `ColorfulResolver` | Linux, Windows, macOS |
| **C / C++** | [`c/`](c/) | Native C11 header (`colorful.h`) + CMake (`COLORFUL_FETCH_PREBUILT`) | Linux, Windows, macOS, iOS, Android, HarmonyOS (`ohos`) |
| **Swift** | [`swift/`](swift/) + [`Package.swift`](Package.swift) | SwiftPM (`CColorful` + `Colorful.xcframework`) | macOS 10.15+, iOS 13+ |
| **.NET / C#** | [`dotnet/`](dotnet/) | `NativeLibrary.SetDllImportResolver` P/Invoke (.NET 8 / netstandard2.0) | Windows, Linux, macOS |
| **JVM / Kotlin** | [`jvm/`](jvm/) | JNA / Android 16KB page-aligned `jniLibs` | Android, Desktop JVM |
| **TypeScript / JS** | [`ts/`](ts/) | `colorful_wasm.wasm` (`moxcms`) | Browser, Node.js, Edge |

### Prebuilt Platform Matrix

| Platform | Architectures / Slices | Archive Format |
|---|---|---|
| **Linux** | `x86_64`, `aarch64`, `armv7` (glibc 2.17+) | `colorful-v<ver>-linux-<arch>-<variant>.tar.gz` |
| **Windows** | `x86_64`, `x86`, `aarch64` (MSVC) | `colorful-v<ver>-windows-<arch>-<variant>.zip` |
| **Apple** | Universal macOS + iOS + iOS Simulator (`Colorful.xcframework`) | `Colorful[-<variant>].xcframework.zip` / `macos-universal-<variant>.tar.gz` |
| **Android** | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` (NDK r27, 16KB page-aligned) | `colorful-v<ver>-android-<abi>-<variant>.tar.gz` |
| **HarmonyOS / OpenHarmony (`ohos`)** | `arm64-v8a` (`aarch64-unknown-linux-ohos`), `x86_64` | `colorful-v<ver>-ohos-<abi>-<variant>.tar.gz` |
| **WebAssembly** | `wasm32-unknown-unknown` (`moxcms` only, `wasm-opt -Oz`) | `colorful-v<ver>-wasm-wasm32-moxcms.tar.gz` |

## Configurable Release Registry (`COLORFUL_REGISTRY`)

All SDKs download prebuilt binaries from GitHub Releases by default:

```bash
COLORFUL_REGISTRY=https://github.com/prtmax/colorful/releases/download
```

To point any SDK (Dart, Rust, Go, Python, SwiftPM, CMake, .NET, JVM, TypeScript) to an internal mirror or CDN, set `COLORFUL_REGISTRY` (or pass the explicit `registry` argument in code):

```bash
export COLORFUL_REGISTRY="https://mirror.example.com/colorful/releases"
```

- **Verification & Caching**: Resolvers verify downloaded archives against `SHA256SUMS` and cache extracted binaries under `~/.cache/colorful` (or platform cache dir / `COLORFUL_CACHE_DIR`).
- **Offline / CI Overrides**: Set `COLORFUL_LIB_PATH=/path/to/libcolorful.so` (or `COLORFUL_LIB_DIR=/path/to/dir`, or `COLORFUL_XCFRAMEWORK_PATH` for SwiftPM), or `COLORFUL_OFFLINE=1` to require a warm cache.
- **Version Decoupling**: Every SDK pins a decoupled `DEFAULT_NATIVE_VERSION = "2.0.0"` constant that can be overridden via `COLORFUL_NATIVE_VERSION` without bumping SDK wrappers.

## Compile-Time vs Runtime Prebuilt Download

Every SDK is **prebuilt-only** (zero build-from-source logic). Choose automatic compile-time bundling or build/Docker pre-fetch depending on your target:

| SDK | Compile-Time / Build-Time Hook | Runtime / Pre-Fetch |
|---|---|---|
| **Dart / Flutter** | Automatic via Dart Native Assets (`dart/hook/build.dart`) | Configure via `pubspec.yaml` `hooks.user_defines.colorful` or `COLORFUL_*` env vars |
| **HarmonyOS (OHOS)** | `dart/ohos/stage_ohos.mjs` in `hvigorfile.ts` (`arm64-v8a` + `x86_64`) | `node dart/ohos/stage_ohos.mjs --out-dir entry/libs --variant moxcms` |
| **Swift (SwiftPM)** | Automatic via `Package.swift` `.binaryTarget` (3 variants + `COLORFUL_REGISTRY` rewrite) | Set `COLORFUL_VARIANT=moxcms\|lcms2\|dual` and `COLORFUL_REGISTRY=...` |
| **C / C++ (CMake)** | `-DCOLORFUL_FETCH_PREBUILT=ON -DCOLORFUL_VARIANT=moxcms` | Or pass `-DCOLORFUL_LIB_DIR=/path/to/lib` |
| **Rust** | Optional `build.rs` pre-fetch with `COLORFUL_FETCH_ON_BUILD=1` | Automatic on `Colorful::open(...)` via `Registry::ensure_library` |
| **Go** | `go run ./cmd/colorful-fetch --variant moxcms` (Docker / CI pre-warm) | Automatic on `colorful.Open(...)` via `colorful.EnsureLibrary` |
| **Python** | `python3 -m colorful fetch --variant moxcms` (Docker / CI pre-warm) | Automatic on `Colorful.open(...)` via `ColorfulResolver` |

### Flutter `pubspec.yaml` Native Assets Configuration

Flutter apps automatically download, SHA-256 verify, and bundle `libcolorful` at build time via `dart/hook/build.dart`. To switch variants or use a mirror registry, add `hooks.user_defines.colorful` to your app's `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    colorful:
      COLORFUL_VARIANT: moxcms          # moxcms (default) | lcms2 | dual
      COLORFUL_REGISTRY: https://github.com/prtmax/colorful/releases/download
      COLORFUL_NATIVE_VERSION: "2.0.0"
```

### Build / Docker Pre-Fetch Examples

```bash
# SwiftPM (select variant at package resolution time)
COLORFUL_VARIANT=dual COLORFUL_REGISTRY=https://mirror.example.com/colorful/releases swift build

# CMake (download prebuilt at configure time)
cmake -S c -B build -DCOLORFUL_FETCH_PREBUILT=ON -DCOLORFUL_VARIANT=lcms2

# Rust (opt-in compile-time pre-fetch via build.rs; off by default for fast offline builds)
COLORFUL_FETCH_ON_BUILD=1 COLORFUL_VARIANT=moxcms cargo build

# Go (pre-warm cache in Docker / CI)
(cd go && go run ./cmd/colorful-fetch --variant moxcms)

# Python (pre-warm cache in Docker / CI)
python3 -m colorful fetch --variant moxcms

# HarmonyOS (stage arm64-v8a + x86_64 libcolorful.so into entry/libs)
node dart/ohos/stage_ohos.mjs --out-dir entry/libs --variant moxcms
```

## ICC Engine Variants

Every release publishes three prebuilt native library variants sharing the exact same C ABI (`colorful_*`):

| Variant | Backend(s) | Recommended Use |
|---|---|---|
| **`moxcms`** | Pure-Rust `moxcms` with Adobe BPC | Smallest binary size, pure-Rust memory safety, WASM & mobile default |
| **`lcms2`** | LittleCMS 2 (`lcms2`) | Strict legacy LittleCMS 2 parity |
| **`dual`** | Both `moxcms` + `lcms2` | Runtime backend selection (`COLORFUL_BACKEND_MOXCMS` / `COLORFUL_BACKEND_LCMS2`) |

## Quickstart

### Dart / Flutter

```dart
import 'package:colorful/colorful.dart';

final sdk = await Colorful.open(variant: 'moxcms');
final dithered = await sdk.halftone.dither(
  DitherAlgorithm.floydSteinberg, grayBytes, width, height,
);
final packed = sdk.halftone.packBitsMsbSync(dithered, width, height);
final jbig = sdk.codec.t82EncodeBandSync(packed.packedBits, packed.alignedWidth, packed.rows);
```

### Rust (Runtime Dynamic Loader)

```rust
use colorful::{Colorful, Config, DitherAlgorithm, T82Options};

let sdk = Colorful::open(Config::default())?;
let dithered = sdk.halftone().dither(DitherAlgorithm::FloydSteinberg, &gray, w, h, 1, 128)?;
let plane = sdk.halftone().pack_bits_msb(&dithered, w, h, 128)?;
let jbig = sdk.codec().t82_encode_band(&plane.packed_bits, plane.aligned_width, plane.rows, T82Options::DEFAULT)?;
```

### Go (`purego`, ZERO `cgo`)

```bash
CGO_ENABLED=0 COLORFUL_LIB_PATH=/path/to/libcolorful.so go test -v ./...
```

```go
lib, err := colorful.Open(colorful.Config{Version: "2.0.0", Variant: "moxcms"})
if err != nil { log.Fatal(err) }
defer lib.Close()

plane, err := lib.Halftone.PackBitsMsb(binary, w, h, 128)
jbig, err := lib.Codec.T82EncodeBand(plane.PackedBits, plane.AlignedWidth, plane.Rows, colorful.T82Default)
```

### Python

```python
from colorful import Colorful, DitherAlgorithm, T82Options

sdk = Colorful.open(version="2.0.0", variant="moxcms")
dithered = sdk.halftone.dither(DitherAlgorithm.FLOYD_STEINBERG, gray, w, h)
plane = sdk.halftone.pack_bits_msb(dithered, w, h)
jbig = sdk.codec.t82_encode_band(plane.packed_bits, plane.aligned_width, plane.rows, options=T82Options.DEFAULT)
```

### C / C++

```c
#include "colorful/colorful.h"

colorful_thermal_options opt;
colorful_thermal_options_init(&opt);
opt.dst_profile = "profiles/cmy_device.icm";
colorful_thermal_engine *engine = colorful_thermal_create(&opt);
```

### Swift (SwiftPM)

```swift
dependencies: [
    .package(url: "https://github.com/prtmax/colorful.git", from: "2.0.0")
]
```

## Documentation

- [Overview & System Boundary](docs/README.md)
- [01 — Output Data Contract (Firmware / Driver)](docs/01-data-contract.md)
- [02 — Mobile App Integration (iOS / Android)](docs/02-mobile-app.md)
- [03 — Desktop / PC Integration (C / Python / Go / C#)](docs/03-pc-integration.md)
- [04 — C ABI Reference (`colorful_*`)](docs/04-c-api-reference.md)

## License

- SDK wrappers, headers, and docs: **MIT** — see [LICENSE](LICENSE).
- Prebuilt native & WebAssembly binaries: distributed for use with `colorful` SDKs — see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
