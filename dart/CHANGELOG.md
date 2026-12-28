## 2.3.1

- Fix iOS device (`ios-arm64`) XCFramework static archive matching in `hook/build.dart` and align XCFramework slice filenames to `libcolorocket.a`.

## 2.3.0

- Encode RGBA8 as JPEG on native and Web with `encodeJpegRgbaSync` and `encodeJpegRgba`.
- Select 4:4:4 or 4:2:0 chroma sampling and optionally disable optimized Huffman tables.

## 2.2.0

- Pass in-memory LUT bytes and an optional label alongside ICC profiles on native and Web.
- Preserve all thermal channel settings and profile paths in WASM JSON.
- Use the verified 2.2.0 native and WebAssembly release archives.

## 2.0.5

- Dedicated Dart & Flutter README with platform capability matrix and complete usage examples for all 6 modules.

## 2.0.4

- Auto-discover the verified native library cached by `hook/build.dart` and desktop bundle directories in `Colorocket.open()`, so `dart test` and CLI apps work out-of-the-box without setting `COLOROCKET_LIB_PATH`.

## 2.0.3

- Streamlined README, documentation, and standard MIT LICENSE.

## 2.0.2

- Automated multi-registry release pipeline verification and SDK metadata polish.

## 2.0.1

- Initial `colorocket` release with unified 6-namespace API (`color`, `image`, `halftone`, `codec`, `sublimation`, `thermal`).
- Dual Native (`dart:ffi` + Dart Native Assets `hook/build.dart` + HarmonyOS `ohos/stage_ohos.mjs`) and Web (`dart:js_interop` -> `colorocket_wasm.wasm`) runtime support.
- Configurable `COLOROCKET_REGISTRY`, `COLOROCKET_VARIANT` (`moxcms` default / `lcms2` / `dual`), `COLOROCKET_NATIVE_VERSION`, and `SHA256SUMS` verification & caching.
