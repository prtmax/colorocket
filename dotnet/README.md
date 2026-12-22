# Colorocket for .NET / C#

High-performance .NET and C# SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing.

## What It Does

`Prtmax.Colorocket.Colorocket` exposes a unified handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`Color`** | ICC profile inspection (`ProbeProfile`), RGBA8 ICC color transforms with Black Point Compensation (`IccTransformRgba`), reverse CMY-to-sRGB proofing (`CmyToSrgbPreview`) |
| **`Image`** | Alpha compositing onto white (`RgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`Halftone`** | 7 dithering algorithms (full-frame `Dither` & streaming strip `DitherStrip`), MSB-first 1-bit packing & unpacking (`PackBitsMsb`, `UnpackBitsMsb`) |
| **`Codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`T82EncodeBand`, `T82DecodeBand`), LZO1X compress/decompress (`Lzo1xCompress`, `Lzo1xDecompress`) |
| **`Sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`EncodeYmc`, `EncodeKPlane`, `EncodeOPlane`, `EncodeSPlane`, `EncodeWPlane`) |
| **`Thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`CreateEngine`, `Convert`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Windows** | `x86_64`, `x86`, `aarch64` | Native (`P/Invoke`) | Targets `net45` (.NET Framework 4.5–4.8.1, VS 2012–2022), `netstandard2.0`, and `net6.0` (.NET 6–10); custom `NativeLibrary.SetDllImportResolver` on .NET 6+ and Win32 `LoadLibraryW` preload on .NET Framework 4.5+ |
| **Linux** | `x86_64`, `aarch64`, `armv7` | Native (`P/Invoke`) | Targets `netstandard2.0` & `net6.0` (.NET 6–10), `COLOROCKET_LIB_PATH` / system loader resolution |
| **macOS** | `arm64`, `x86_64` (Universal) | Native (`P/Invoke`) | Targets `netstandard2.0` & `net6.0` (.NET 6–10), Universal `libcolorocket.dylib` |
| **Blazor WebAssembly** | `browser-wasm` | WebAssembly (`IColorocketWasmBridge`) | Bridge interface for binding `colorocket_wasm.wasm` via `[JSImport]` / `IJSInProcessRuntime` |

Source code targets **C# 7.3**, compatible with **Visual Studio 2017 (15.7+), Visual Studio 2019, and Visual Studio 2022+**.

## Installation

```bash
dotnet add package Colorocket
```

Place the platform `libcolorocket` shared library (`colorocket.dll` / `libcolorocket.so` / `libcolorocket.dylib`) in your output directory, or point to it via `ColorocketConfig.LibraryPath` / `COLOROCKET_LIB_PATH`.

## Usage

### Initialization

```csharp
using Prtmax.Colorocket;

var sdk = Colorocket.Open(new ColorocketConfig
{
    LibraryPath = Environment.GetEnvironmentVariable("COLOROCKET_LIB_PATH"),
});
Console.WriteLine($"Colorocket native version: {sdk.Version}");
```

### 1. Color (`sdk.Color`)

```csharp
// Inspect an ICC profile
ProfileInfo info = sdk.Color.ProbeProfile(dstIccBytes);
Console.WriteLine($"{info.Description} ({info.Colorspace}, {info.Channels}ch)");

// Transform RGBA8 pixels from sRGB (srcIcc: null) to dstIcc, preserving alpha
byte[] transformed = sdk.Color.IccTransformRgba(
    srcIcc: null,
    dstIcc: dstIccBytes,
    rgbaIn: rgbaBytes,
    width: width,
    height: height,
    intent: IccIntent.Perceptual,
    bpc: true);

// Reverse-transform planar CMY into sRGB RGB8 preview
PreviewImage preview = sdk.Color.CmyToSrgbPreview(
    dstIcc: dstIccBytes,
    c: cPlane,
    m: mPlane,
    y: yPlane,
    width: width,
    height: height);
Console.WriteLine($"Preview method: {preview.Method}");
```

### 2. Image (`sdk.Image`)

```csharp
// Composite RGBA8 onto white background -> RGB8
byte[] rgb = sdk.Image.RgbaToRgbWhite(rgbaBytes, (int)(width * height));

// Separate RGB8 into CMYK, CMY, or monochrome darkness
CmykPlanes cmyk = sdk.Image.RgbToCmykPlanes(rgb, width, height);
CmyPlanes cmy = sdk.Image.RgbToCmyPlanes(rgb, width, height);
byte[] mono = sdk.Image.RgbToMonoDarkness(rgb, width, height);

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
byte[] beautified = sdk.Image.VerticalLineBeautify(rgbaBytes, width, height);

// Compute N-up print canvas layout
CanvasGeometry geom = sdk.Image.ComputeCanvasGeometry(new CanvasGeometryRequest
{
    PaperWidthMm = 210.0,
    PaperHeightMm = 297.0,
    DpiX = 300,
    DpiY = 300,
    Nup = 2,
});
Console.WriteLine($"Page: {geom.PageWidthPx}x{geom.PageHeightPx}, slots: {geom.SlotRects.Count}");

// Extract & apply EXIF orientation
int orientation = sdk.Image.ExifOrientation(jpegBytes);
var (rotatedRgb, outW, outH) = sdk.Image.ApplyOrientation(rgb, (int)width, (int)height, orientation);
```

### 3. Halftone (`sdk.Halftone`)

```csharp
// Full-frame dithering
byte[] dithered = sdk.Halftone.Dither(
    DitherAlgorithm.FloydSteinberg,
    mono,
    width,
    height,
    channels: 1,
    threshold: 128);

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
PackedBitPlane plane = sdk.Halftone.PackBitsMsb(dithered, width, height, threshold: 128);
byte[] unpacked = sdk.Halftone.UnpackBitsMsb(plane, width);
```

### 4. Codec (`sdk.Codec`)

```csharp
// ITU-T T.82 (JBIG-1) band encode & decode
byte[] jbig = sdk.Codec.T82EncodeBand(
    plane.PackedBits,
    plane.AlignedWidth,
    plane.Rows,
    T82Options.Default);
byte[] decodedBits = sdk.Codec.T82DecodeBand(
    jbig,
    plane.AlignedWidth,
    plane.Rows,
    T82Options.Default);

// LZO1X compression & decompression
byte[] compressed = sdk.Codec.Lzo1xCompress(rgb);
byte[] restored = sdk.Codec.Lzo1xDecompress(compressed, rgb.Length);
```

### 5. Sublimation (`sdk.Sublimation`)

```csharp
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
YmcPlanes ymc = sdk.Sublimation.EncodeYmc(rgbaBytes, width, height);

// Encode K, O, S, W ribbon planes
byte[] kPlane = sdk.Sublimation.EncodeKPlane(mono, width, height);
var spec = new RibbonPlaneSpec
{
    PrintSide = 0,
    Width = width,
    Height = height,
    RibbonType = 0,
    PrintMode = 0,
};
byte[] oPlane = sdk.Sublimation.EncodeOPlane(spec);
byte[] sPlane = sdk.Sublimation.EncodeSPlane(mono, spec);
byte[] wPlane = sdk.Sublimation.EncodeWPlane(mono, spec);
```

### 6. Thermal (`sdk.Thermal`)

```csharp
var opts = new ThermalOptions
{
    FitEnabled = true,
    FrameWidth = 640,
    FrameHeight = 1024,
    SharpenEnabled = true,
    LutEnabled = true,
};

using var engine = sdk.Thermal.CreateEngine(opts, dstIcc: dstIccBytes);
ThermalOutput result = engine.Run(rgb, (int)width, (int)height);
PreviewImage proof = engine.Preview(result);
Console.WriteLine($"Thermal output: {result.Width}x{result.Height}, proof: {proof.Method}");
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `ColorocketConfig.Variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `ColorocketConfig.Registry` | GitHub Releases | Custom mirror base URL (used by `ColorocketRegistry.ArtifactUrl`) |
| `COLOROCKET_LIB_PATH` / `ColorocketConfig.LibraryPath` | Auto-discovered | Explicit path to `colorocket.dll` / `libcolorocket.so` / `libcolorocket.dylib` |

## License

MIT
