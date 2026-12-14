## 2.0.3

- Streamlined README, documentation, and standard MIT LICENSE.

## 2.0.2

- Automated multi-registry release pipeline verification and SDK metadata polish.

## 2.0.1

- Initial `colorocket` release with unified 6-namespace API (`color`, `image`, `halftone`, `codec`, `sublimation`, `thermal`).
- Dual Native (`dart:ffi` + Dart Native Assets `hook/build.dart` + HarmonyOS `ohos/stage_ohos.mjs`) and Web (`dart:js_interop` -> `colorocket_wasm.wasm`) runtime support.
- Configurable `COLOROCKET_REGISTRY`, `COLOROCKET_VARIANT` (`moxcms` default / `lcms2` / `dual`), `COLOROCKET_NATIVE_VERSION`, and `SHA256SUMS` verification & caching.
