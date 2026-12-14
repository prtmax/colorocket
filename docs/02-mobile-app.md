# 02 — Mobile App Integration (iOS & Android)

## Key Rules for Mobile

1. **Reuse `colorful_engine` across frames**: Engine creation parses the ICC profile and builds the transform (~50–70 ms). Create once when settings/profile change and reuse for every print job.
2. **Pass ICC profiles from memory**: Bundle `cmy_device.icm` in app assets/resources, read the bytes, and pass them via `colorful_thermal_create_ex()` / `colorful_thermal_create_with_backend()` (`dst_icc`, `dst_icc_size`) instead of relying on filesystem paths.
3. **Pass decoded bitmap pixels with stride**: Android `Bitmap` and iOS `CGImage` often have padded row strides (`rowBytes`). Pass them directly to `colorful_thermal_run_ex()` with `COLORFUL_PIXEL_RGBA8` or `COLORFUL_PIXEL_BGRA8`.
4. **Handle EXIF orientation before conversion**: If your image decoder does not auto-apply EXIF orientation, use `colorful_exif_orientation()` and `colorful_apply_orientation()`.

## iOS / macOS (SwiftPM)

Add `https://github.com/prtmax/colorful.git` to your Swift package dependencies (`Colorful` product).

```swift
import Colorful

let iccData = try Data(contentsOf: profileURL)
var opts = ColorfulOptions()
opts.dstProfile = "" // using in-memory ICC bytes

let engine = try ColorfulEngine(options: opts, dstIcc: iccData, backend: .default)
let result = try engine.run(
    pixels: rgbaData,
    width: Int32(imageWidth),
    height: Int32(imageHeight),
    stride: bytesPerRow,
    format: .rgba8
)
// result.planes contains 3 * result.width * result.height bytes (Y, M, C planes)
```

## Android (Kotlin / JNA)

Place the release Android `.so` files under `app/src/main/jniLibs/<abi>/libcolorful.so` (`arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` — all built with NDK r27 16KB page alignment).

```kotlin
import com.prtmax.colorful.ColorfulEngine
import com.prtmax.colorful.IccBackend
import com.prtmax.colorful.PixelFormat

val iccBytes = context.assets.open("profiles/cmy_device.icm").use { it.readBytes() }
val opts = ColorfulEngine.defaultOptions().apply { dst_profile = "" }

ColorfulEngine.create(opts, dstIcc = iccBytes, backend = IccBackend.DEFAULT).use { engine ->
    val output = engine.runEx(rgbaBytes, width, height, stride.toLong(), PixelFormat.RGBA8)
    // Send output.planes to printer transport
}
```

## HarmonyOS / OpenHarmony (`ohos`)

Prebuilt HarmonyOS NEXT / OpenHarmony (API 12+) shared libraries are published for `arm64-v8a` (`aarch64-unknown-linux-ohos`) and `x86_64` (`x86_64-unknown-linux-ohos`) across all three ICC variants (`moxcms` recommended default, `lcms2`, `dual`):

- Archive: `colorful-v<ver>-ohos-arm64-v8a-moxcms.tar.gz` / `colorful-v<ver>-ohos-x86_64-moxcms.tar.gz`
- Contents: `lib/libcolorful.so` (zero `libace_napi.z.so` dependency, pure C ABI) + `include/colorful/colorful.h`
- Consume directly from C/C++ native modules, Flutter OHOS (`dart:ffi`), or a thin ArkTS N-API bridge, passing in-memory ICC bytes from `rawfile` resources via `colorful_thermal_create_with_backend()`.
