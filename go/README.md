# Colorocket for Go

High-performance, **zero-CGO** Go SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing — supporting both **Native (`purego`)** and **WebAssembly (`GOOS=js GOARCH=wasm`)**.

## What It Does

`colorocket.Colorocket` exposes a unified handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`Color`** | ICC profile inspection (`ProbeProfile`), RGBA8 ICC color transforms with Black Point Compensation (`IccTransformRgba`), reverse CMY-to-sRGB proofing (`CmyToSrgbPreview`) |
| **`Image`** | Alpha compositing onto white (`RgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`Halftone`** | 7 dithering algorithms (full-frame `Dither` & streaming strip `DitherStrip`), MSB-first 1-bit packing & unpacking (`PackBitsMsb`, `UnpackBitsMsb`) |
| **`Codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`T82EncodeBand`, `T82DecodeBand`), LZO1X compress/decompress (`Lzo1xCompress`, `Lzo1xDecompress`) |
| **`Sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`EncodeYmc`, `EncodeKPlane`, `EncodeOPlane`, `EncodeSPlane`, `EncodeWPlane`) |
| **`Thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`NewEngine`, `Convert`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Linux** | `amd64`, `arm64` | Native (`purego`, `CGO_ENABLED=0`) | Zero CGO, cross-compiles cleanly, SHA-256 verified auto-download & caching, `cmd/colorocket-fetch` CLI |
| **macOS** | `arm64`, `amd64` (Universal) | Native (`purego`, `CGO_ENABLED=0`) | Zero CGO, Universal `.dylib`, SHA-256 verified auto-download & caching |
| **Windows** | `amd64`, `arm64`, `386` | Native (`purego`, `CGO_ENABLED=0`) | Zero CGO, native `.dll` loading, SHA-256 verified auto-download & caching |
| **Web (WASM)** | `wasm` (`GOOS=js GOARCH=wasm`) | WebAssembly (`syscall/js`) | Bridges to `colorocket_wasm.wasm` via `Open` (`globalThis.colorocketWasm`) or `OpenWithWasmModule` |

## Installation

```bash
go get github.com/prtmax/colorocket/go@v2.0.5
```

Optionally pre-fetch and cache the verified native library:

```bash
go run github.com/prtmax/colorocket/go/cmd/colorocket-fetch@v2.0.5
```

## Usage

### Initialization

```go
package main

import (
	"fmt"
	"log"

	colorocket "github.com/prtmax/colorocket/go"
)

func main() {
	// Auto-resolves local library or downloads, SHA-256 verifies, and caches it (zero CGO)
	sdk, err := colorocket.Open(colorocket.Config{})
	if err != nil {
		log.Fatal(err)
	}
	defer sdk.Close()

	fmt.Println("Colorocket native version:", sdk.Version())
}
```

### 1. Color (`sdk.Color`)

```go
// Inspect an ICC profile
info, err := sdk.Color.ProbeProfile(dstICC, colorocket.BackendDefault)
if err != nil {
	log.Fatal(err)
}
fmt.Printf("%s (%s, %dch)\n", info.Description, info.Colorspace, info.Channels)

// Transform RGBA8 pixels from sRGB (nil) to dstICC, preserving alpha
transformed, err := sdk.Color.IccTransformRgba(
	nil, dstICC, rgbaBytes, width, height,
	colorocket.IntentPerceptual, true, colorocket.BackendDefault,
)

// Reverse-transform planar CMY into sRGB RGB8 preview
preview, err := sdk.Color.CmyToSrgbPreview(
	dstICC, cPlane, mPlane, yPlane, width, height, colorocket.BackendDefault,
)
fmt.Println("Preview method:", preview.Method)
```

### 2. Image (`sdk.Image`)

```go
// Composite RGBA8 onto white background -> RGB8
rgb, err := sdk.Image.RgbaToRgbWhite(rgbaBytes, int(width*height))

// Separate RGB8 into CMYK, CMY, or monochrome darkness
cmyk, err := sdk.Image.RgbToCmykPlanes(rgb, width, height)
cmy, err := sdk.Image.RgbToCmyPlanes(rgb, width, height)
mono, err := sdk.Image.RgbToMonoDarkness(rgb, width, height)

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
beautified, err := sdk.Image.VerticalLineBeautify(rgbaBytes, width, height)

// Compute N-up print canvas layout
geom, err := sdk.Image.ComputeCanvasGeometry(colorocket.CanvasGeometryRequest{
	PaperWidthMM:  210.0,
	PaperHeightMM: 297.0,
	DpiX:          300,
	DpiY:          300,
	Nup:           2,
})
fmt.Printf("Page: %dx%d, slots: %d\n", geom.PageWidthPx, geom.PageHeightPx, len(geom.SlotRects))

// Extract & apply EXIF orientation
orientation, err := sdk.Image.ExifOrientation(jpegBytes)
oriented, err := sdk.Image.ApplyOrientation(rgb, int32(width), int32(height), orientation)
```

### 3. Halftone (`sdk.Halftone`)

```go
// Full-frame dithering
dithered, err := sdk.Halftone.Dither(
	colorocket.DitherFloydSteinberg, mono, width, height, 1, 128,
)

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
plane, err := sdk.Halftone.PackBitsMsb(dithered, width, height, 128)
unpacked, err := sdk.Halftone.UnpackBitsMsb(plane, width)
```

### 4. Codec (`sdk.Codec`)

```go
// ITU-T T.82 (JBIG-1) band encode & decode
jbig, err := sdk.Codec.T82EncodeBand(
	plane.PackedBits, plane.AlignedWidth, plane.Rows, colorocket.T82Default,
)
decodedBits, err := sdk.Codec.T82DecodeBand(
	jbig, plane.AlignedWidth, plane.Rows, colorocket.T82Default,
)

// LZO1X compression & decompression
compressed, err := sdk.Codec.Lzo1xCompress(rgb)
restored, err := sdk.Codec.Lzo1xDecompress(compressed, len(rgb))
```

### 5. Sublimation (`sdk.Sublimation`)

```go
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
ymc, err := sdk.Sublimation.EncodeYmc(rgbaBytes, width, height)

// Encode K, O, S, W ribbon planes
kPlane, err := sdk.Sublimation.EncodeKPlane(mono, width, height)
spec := colorocket.RibbonPlaneSpec{
	PrintSide:  0,
	Width:      width,
	Height:     height,
	RibbonType: 0,
	PrintMode:  0,
}
oPlane, err := sdk.Sublimation.EncodeOPlane(spec)
sPlane, err := sdk.Sublimation.EncodeSPlane(mono, spec)
wPlane, err := sdk.Sublimation.EncodeWPlane(mono, spec)
```

### 6. Thermal (`sdk.Thermal`)

```go
opts := sdk.Thermal.DefaultOptions()
opts.FitEnabled = true
opts.FrameWidth = 640
opts.FrameHeight = 1024
opts.SharpenEnabled = true
opts.LutEnabled = true

engine, err := sdk.Thermal.NewEngine(opts, nil, dstICC)
if err != nil {
	log.Fatal(err)
}
defer engine.Close()

result, err := engine.Run(rgb, int32(width), int32(height))
proof, err := engine.Preview(result.Planes, result.Width, result.Height)
fmt.Printf("Thermal output: %dx%d, proof: %s\n", result.Width, result.Height, proof.Method)
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `Config.Variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `Config.Registry` | GitHub Releases | Custom mirror base URL for prebuilt binaries |
| `COLOROCKET_LIB_PATH` / `Config.LibPath` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |
| `COLOROCKET_CACHE_DIR` / `Config.CacheDir` | OS cache dir | Local cache directory for downloaded artifacts |

## License

MIT
