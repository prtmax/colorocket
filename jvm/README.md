# Colorocket for JVM / Kotlin

High-performance JVM & Kotlin (and Java-interoperable) SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing.

## What It Does

`com.prtmax.colorocket.Colorocket` exposes a unified handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color`** | ICC profile inspection (`probeProfile`), RGBA8 ICC color transforms with Black Point Compensation (`iccTransformRgba`), reverse CMY-to-sRGB proofing (`cmyToSrgbPreview`) |
| **`image`** | Alpha compositing onto white (`rgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`halftone`** | 7 dithering algorithms (full-frame `dither` & streaming strip `ditherStrip`), MSB-first 1-bit packing & unpacking (`packBitsMsb`, `unpackBitsMsb`) |
| **`codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`t82EncodeBand`, `t82DecodeBand`), LZO1X compress/decompress (`lzo1xCompress`, `lzo1xDecompress`) |
| **`sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encodeYmc`, `encodeKPlane`, `encodeOPlane`, `encodeSPlane`, `encodeWPlane`) |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`createEngine`, `convert`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Linux (JVM 17+)** | `x86_64`, `aarch64`, `armv7` | Native (JNA) | Kotlin-idiomatic data classes + Java interop (`@JvmStatic`/`@JvmOverloads`), `Closeable` `ColorocketThermalEngine` |
| **macOS (JVM 17+)** | `arm64`, `x86_64` (Universal) | Native (JNA) | Universal `libcolorocket.dylib`, full Kotlin & Java interop |
| **Windows (JVM 17+)** | `x86_64`, `x86`, `aarch64` | Native (JNA) | Native `colorocket.dll`, full Kotlin & Java interop |
| **Android (JVM / ART)** | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` | Native (JNA) | Bundle 16 KB page-aligned `libcolorocket.so` in `jniLibs/` |

## Installation

Add the GitHub Packages Maven repository and dependency in `build.gradle.kts`:

```kotlin
repositories {
    mavenCentral()
    maven {
        url = uri("https://maven.pkg.github.com/prtmax/colorocket")
        credentials {
            username = System.getenv("GITHUB_ACTOR")
            password = System.getenv("GITHUB_TOKEN")
        }
    }
}

dependencies {
    implementation("com.prtmax:colorocket:2.0.5")
}
```

Ensure `libcolorocket` (`libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll`) is on `jna.library.path`, the system library path, or configured via `COLOROCKET_LIB_PATH` / `ColorocketConfig(libraryPath = ...)`.

## Usage

### Initialization

```kotlin
import com.prtmax.colorocket.*

val sdk = Colorocket.open(
    ColorocketConfig(libraryPath = System.getenv("COLOROCKET_LIB_PATH"))
)
println("Colorocket native version: ${sdk.version()}")
```

### 1. Color (`sdk.color`)

```kotlin
// Inspect an ICC profile
val info = sdk.color.probeProfile(dstIccBytes)
println("${info.description} (${info.colorspace}, ${info.channels}ch)")

// Transform RGBA8 pixels from sRGB (srcIcc = null) to dstIcc, preserving alpha
val transformed = sdk.color.iccTransformRgba(
    srcIcc = null,
    dstIcc = dstIccBytes,
    rgbaIn = rgbaBytes,
    width = width,
    height = height,
    intent = IccIntent.PERCEPTUAL,
    bpc = true,
)

// Reverse-transform planar CMY into sRGB RGB8 preview
val preview = sdk.color.cmyToSrgbPreview(
    dstIcc = dstIccBytes,
    c = cPlane,
    m = mPlane,
    y = yPlane,
    width = width,
    height = height,
)
println("Preview method: ${preview.method}")
```

### 2. Image (`sdk.image`)

```kotlin
// Composite RGBA8 onto white background -> RGB8
val rgb = sdk.image.rgbaToRgbWhite(rgbaBytes, width * height)

// Separate RGB8 into CMYK, CMY, or monochrome darkness
val cmyk = sdk.image.rgbToCmykPlanes(rgb, width, height)
val cmy = sdk.image.rgbToCmyPlanes(rgb, width, height)
val mono = sdk.image.rgbToMonoDarkness(rgb, width, height)

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
val beautified = sdk.image.verticalLineBeautify(rgbaBytes, width, height)

// Compute N-up print canvas layout
val geom = sdk.image.computeCanvasGeometry(
    CanvasGeometryRequest(
        paperWidthMm = 210.0,
        paperHeightMm = 297.0,
        dpiX = 300,
        dpiY = 300,
        nup = 2,
    )
)
println("Page: ${geom.pageWidthPx}x${geom.pageHeightPx}, slots: ${geom.slotRects.size}")

// Extract & apply EXIF orientation
val orientation = sdk.image.exifOrientation(jpegBytes)
val (rotatedRgb, outW, outH) = sdk.image.applyOrientation(rgb, width, height, orientation)
```

### 3. Halftone (`sdk.halftone`)

```kotlin
// Full-frame dithering
val dithered = sdk.halftone.dither(
    algo = DitherAlgorithm.FLOYD_STEINBERG,
    bufIn = mono,
    width = width,
    height = height,
    channels = 1,
    threshold = 128,
)

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
val plane = sdk.halftone.packBitsMsb(dithered, width, height, threshold = 128)
val unpacked = sdk.halftone.unpackBitsMsb(plane, width)
```

### 4. Codec (`sdk.codec`)

```kotlin
// ITU-T T.82 (JBIG-1) band encode & decode
val jbig = sdk.codec.t82EncodeBand(
    packedBits = plane.packedBits,
    alignedWidth = plane.alignedWidth,
    rows = plane.rows,
    options = T82Options.DEFAULT,
)
val decodedBits = sdk.codec.t82DecodeBand(
    jbigPayload = jbig,
    alignedWidth = plane.alignedWidth,
    rows = plane.rows,
    options = T82Options.DEFAULT,
)

// LZO1X compression & decompression
val compressed = sdk.codec.lzo1xCompress(rgb)
val restored = sdk.codec.lzo1xDecompress(compressed, rgb.size)
```

### 5. Sublimation (`sdk.sublimation`)

```kotlin
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
val ymc = sdk.sublimation.encodeYmc(rgbaBytes, width, height)

// Encode K, O, S, W ribbon planes
val kPlane = sdk.sublimation.encodeKPlane(mono, width, height)
val spec = RibbonPlaneSpec(
    printSide = 0,
    width = width,
    height = height,
    ribbonType = 0,
    printMode = 0,
)
val oPlane = sdk.sublimation.encodeOPlane(spec)
val sPlane = sdk.sublimation.encodeSPlane(mono, spec)
val wPlane = sdk.sublimation.encodeWPlane(mono, spec)
```

### 6. Thermal (`sdk.thermal`)

```kotlin
val opts = sdk.thermal.defaultOptions().apply {
    fit_enabled = 1
    frame_width = 640
    frame_height = 1024
    sharpen_enabled = 1
    lut_enabled = 1
}

sdk.thermal.createEngine(options = opts, dstIcc = dstIccBytes).use { engine ->
    val result = engine.run(rgb, width, height)
    val proof = engine.preview(result)
    println("Thermal output: ${result.width}x${result.height}, proof: ${proof.method}")
}
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `ColorocketConfig.variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `ColorocketConfig.registry` | GitHub Releases | Custom mirror base URL (used by `ColorocketRegistry.artifactUrl`) |
| `COLOROCKET_LIB_PATH` / `ColorocketConfig.libraryPath` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |

## License

MIT
