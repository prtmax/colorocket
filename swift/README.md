# Colorocket for Swift (iOS & macOS)

High-performance Swift SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing — distributed via Swift Package Manager with prebuilt XCFrameworks.

## What It Does

`Colorocket` exposes a unified handle (`Colorocket.shared` or `Colorocket()`) with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color`** | ICC profile inspection (`probeProfile`), RGBA8 ICC color transforms with Black Point Compensation (`iccTransformRgba`), reverse CMY-to-sRGB proofing (`cmyToSrgbPreview`) |
| **`image`** | Alpha compositing onto white (`rgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`halftone`** | 7 dithering algorithms (full-frame `dither` & streaming strip `ditherStrip`), MSB-first 1-bit packing & unpacking (`packBitsMsb`, `unpackBitsMsb`) |
| **`codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`t82EncodeBand`, `t82DecodeBand`), LZO1X compress/decompress (`lzo1xCompress`, `lzo1xDecompress`) |
| **`sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encodeYmc`, `encodeKPlane`, `encodeOPlane`, `encodeSPlane`, `encodeWPlane`) |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`createEngine`, `convert`) |

## Supported Platforms & Capabilities

| Platform | Minimum OS | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|---|
| **iOS (Device)** | iOS 13.0+ | `arm64` | Native (`XCFramework`) | Checksum-verified SwiftPM binary target, zero manual linking, ARC-managed `ColorocketThermalEngine` |
| **iOS (Simulator)** | iOS 13.0+ | `arm64`, `x86_64` | Native (`XCFramework`) | Seamless Apple Silicon & Intel Simulator support |
| **macOS** | macOS 10.15+ | `arm64`, `x86_64` (Universal) | Native (`XCFramework`) | Universal Apple Silicon & Intel binary, native `Data` zero-copy bridging |

## Installation

Add `Colorocket` to your `Package.swift` dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/prtmax/colorocket.git", from: "2.0.5")
]
```

Then add `"Colorocket"` to your target's dependencies:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "Colorocket", package: "colorocket")
    ]
)
```

SwiftPM automatically downloads and checksum-verifies the prebuilt `Colorocket.xcframework.zip`.

## Usage

### Initialization

```swift
import Colorocket
import Foundation

let sdk = Colorocket.shared
print("Colorocket native version:", sdk.version())
```

### 1. Color (`sdk.color`)

```swift
// Inspect an ICC profile
let info = try sdk.color.probeProfile(iccData: dstIccData)
print("\(info.description) (\(info.colorspace), \(info.channels)ch)")

// Transform RGBA8 pixels from sRGB (srcIcc: nil) to dstIcc, preserving alpha
let transformed = try sdk.color.iccTransformRgba(
    srcIcc: nil,
    dstIcc: dstIccData,
    rgbaIn: rgbaData,
    width: width,
    height: height,
    intent: .perceptual,
    bpc: true
)

// Reverse-transform planar CMY into sRGB RGB8 preview
let preview = try sdk.color.cmyToSrgbPreview(
    dstIcc: dstIccData,
    c: cPlane,
    m: mPlane,
    y: yPlane,
    width: width,
    height: height
)
print("Preview method:", preview.method)
```

### 2. Image (`sdk.image`)

```swift
// Composite RGBA8 onto white background -> RGB8
let rgb = try sdk.image.rgbaToRgbWhite(rgbaIn: rgbaData, pixelCount: Int(width * height))

// Separate RGB8 into CMYK, CMY, or monochrome darkness
let cmyk = try sdk.image.rgbToCmykPlanes(rgbIn: rgb, width: width, height: height)
let cmy = try sdk.image.rgbToCmyPlanes(rgbIn: rgb, width: width, height: height)
let mono = try sdk.image.rgbToMonoDarkness(rgbIn: rgb, width: width, height: height)

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
let beautified = try sdk.image.verticalLineBeautify(rgbaIn: rgbaData, width: width, height: height)

// Compute N-up print canvas layout
let geom = try sdk.image.computeCanvasGeometry(
    CanvasGeometryRequest(
        paperWidthMm: 210.0,
        paperHeightMm: 297.0,
        dpiX: 300,
        dpiY: 300,
        nup: 2
    )
)
print("Page: \(geom.pageWidthPx)x\(geom.pageHeightPx), slots: \(geom.slotRects.count)")

// Extract & apply EXIF orientation
let orientation = try sdk.image.exifOrientation(data: jpegData)
let oriented = try sdk.image.applyOrientation(
    rgb: rgb,
    width: Int32(width),
    height: Int32(height),
    orientation: orientation
)
```

### 3. Halftone (`sdk.halftone`)

```swift
// Full-frame dithering
let dithered = try sdk.halftone.dither(
    algo: .floydSteinberg,
    bufIn: mono,
    width: width,
    height: height,
    channels: 1,
    threshold: 128
)

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
let plane = try sdk.halftone.packBitsMsb(
    channelIn: dithered,
    width: width,
    rows: height,
    threshold: 128
)
let unpacked = try sdk.halftone.unpackBitsMsb(plane: plane, width: width)
```

### 4. Codec (`sdk.codec`)

```swift
// ITU-T T.82 (JBIG-1) band encode & decode
let jbig = try sdk.codec.t82EncodeBand(
    packedBits: plane.packedBits,
    alignedWidth: plane.alignedWidth,
    rows: plane.rows,
    options: .default
)
let decodedBits = try sdk.codec.t82DecodeBand(
    jbigPayload: jbig,
    alignedWidth: plane.alignedWidth,
    rows: plane.rows,
    options: .default
)

// LZO1X compression & decompression
let compressed = try sdk.codec.lzo1xCompress(input: rgb)
let restored = try sdk.codec.lzo1xDecompress(input: compressed, expectedLen: rgb.count)
```

### 5. Sublimation (`sdk.sublimation`)

```swift
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
let ymc = try sdk.sublimation.encodeYmc(rgba: rgbaData, width: width, height: height)

// Encode K, O, S, W ribbon planes
let kPlane = try sdk.sublimation.encodeKPlane(gray: mono, width: width, height: height)
let spec = RibbonPlaneSpec(
    printSide: 0,
    width: width,
    height: height,
    ribbonType: 0,
    printMode: 0
)
let oPlane = try sdk.sublimation.encodeOPlane(spec: spec)
let sPlane = try sdk.sublimation.encodeSPlane(gray: mono, spec: spec)
let wPlane = try sdk.sublimation.encodeWPlane(gray: mono, spec: spec)
```

### 6. Thermal (`sdk.thermal`)

```swift
var opts = ThermalOptions()
opts.fitEnabled = true
opts.frameWidth = 640
opts.frameHeight = 1024
opts.sharpenEnabled = true
opts.lutEnabled = true

let engine = try sdk.thermal.createEngine(options: opts, dstIcc: dstIccData)
defer { engine.close() }

let result = try engine.run(rgb: rgb, width: Int32(width), height: Int32(height))
let proof = try engine.preview(result)
print("Thermal output: \(result.width)x\(result.height), proof: \(proof.method)")
```

## Configuration

Configure `Package.swift` binary resolution via environment variables at resolve/build time:

| Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` | GitHub Releases | Custom mirror base URL for prebuilt XCFrameworks |
| `COLOROCKET_XCFRAMEWORK_PATH` | — | Path to a local `.xcframework` bundle |
| `COLOROCKET_LIB_DIR` | — | Local directory containing `libcolorocket.dylib` for development |

## License

MIT
