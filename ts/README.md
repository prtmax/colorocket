# Colorocket for TypeScript & JavaScript

High-performance TypeScript and JavaScript SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing — supporting both **Node.js** and **Browsers / Edge (WebAssembly)**.

## What It Does

`Colorocket` exposes a unified handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color`** | RGBA8 ICC color transforms with Black Point Compensation (`iccTransformRgba`), reverse CMY-to-sRGB proofing (`cmyToSrgbPreview`) |
| **`image`** | Alpha compositing onto white (`rgbaToRgbWhite`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry |
| **`halftone`** | 7 dithering algorithms (full-frame `dither` & streaming strip `ditherStrip`), MSB-first 1-bit packing & unpacking (`packBitsMsb`, `unpackBitsMsb`) |
| **`codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`t82EncodeBand`, `t82DecodeBand`), LZO1X compress/decompress (`lzo1xCompress`, `lzo1xDecompress`) |
| **`sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encodeYmc`, `encodeKPlane`, `encodeOPlane`, `encodeSPlane`, `encodeWPlane`) |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, thermal history) via `convertRgba` or reusable `createEngine` |

## Supported Platforms & Capabilities

| Platform / Runtime | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Node.js (Linux)** | `x86_64`, `aarch64`, `armv7` | Native (`koffi` FFI) or WASM fallback | Auto-downloads & SHA-256 verifies native binary when `koffi` is installed; seamless WASM fallback |
| **Node.js (macOS)** | `arm64`, `x86_64` (Universal) | Native (`koffi` FFI) or WASM fallback | Universal `.dylib` via `koffi` or `colorocket_wasm.wasm` |
| **Node.js (Windows)** | `x86_64`, `x86`, `aarch64` | Native (`koffi` FFI) or WASM fallback | Native `.dll` via `koffi` or `colorocket_wasm.wasm` |
| **Browsers (Chrome, Safari, Firefox, Edge)** | `wasm32` | WebAssembly (`colorocket/web`) | Zero-dependency ESM bundle, works in main thread & Web Workers |
| **Edge Runtimes (Cloudflare Workers, Deno, Bun)** | `wasm32` | WebAssembly (`colorocket/web`) | Runs directly on `WebAssembly.Module` / `Uint8Array` buffers |

## Installation

```bash
npm install colorocket
```

To enable native FFI acceleration in Node.js (optional — falls back to WebAssembly automatically):

```bash
npm install koffi
```

## Usage

### Initialization

```ts
import {
  Colorocket,
  DitherAlgorithm,
  IccIntent,
  PixelFormat,
  T82Options,
} from "colorocket";

// Node.js: auto-loads native library (with koffi) or falls back to WASM.
// Browser: loads colorocket_wasm.wasm via wasmUrl / wasmModule.
const sdk = await Colorocket.init();
console.log("Colorocket version:", sdk.version());
```

For explicit Browser / Worker setup with a local WASM URL:

```ts
import { Colorocket } from "colorocket/web";

const sdk = await Colorocket.init({
  wasmUrl: "/assets/colorocket_wasm.wasm",
});
```

### 1. Color (`sdk.color`)

```ts
// Transform RGBA8 pixels from sRGB (srcIcc: null) to dstIcc, preserving alpha
const transformed = sdk.color.iccTransformRgba(
  null,
  dstIccBytes,
  rgbaBytes,
  width,
  height,
  IccIntent.Perceptual,
  true
);

// Reverse-transform planar CMY into sRGB RGB8 preview
const previewRgb = sdk.color.cmyToSrgbPreview(
  dstIccBytes,
  cPlane,
  mPlane,
  yPlane,
  width,
  height
);
```

### 2. Image (`sdk.image`)

```ts
// Composite RGBA8 onto white background -> RGB8
const rgb = sdk.image.rgbaToRgbWhite(rgbaBytes, width * height);

// Separate RGB8 into CMYK, CMY, or monochrome darkness
const cmyk = sdk.image.rgbToCmykPlanes(rgb, width, height);
const cmy = sdk.image.rgbToCmyPlanes(rgb, width, height);
const mono = sdk.image.rgbToMonoDarkness(rgb, width, height);

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
const beautified = sdk.image.verticalLineBeautify(rgbaBytes, width, height);

// Compute N-up print canvas layout
const geom = sdk.image.computeCanvasGeometry({
  paperWidthMm: 210,
  paperHeightMm: 297,
  dpiX: 300,
  dpiY: 300,
  nup: 2,
});
console.log(`Page: ${geom.pageWidthPx}x${geom.pageHeightPx}, slots: ${geom.slotRects.length}`);
```

### 3. Halftone (`sdk.halftone`)

```ts
// Full-frame dithering
const dithered = sdk.halftone.dither(
  DitherAlgorithm.FloydSteinberg,
  mono,
  width,
  height,
  1,
  128
);

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
const plane = sdk.halftone.packBitsMsb(dithered, width, height, 128);
const unpacked = sdk.halftone.unpackBitsMsb(plane, width);
```

### 4. Codec (`sdk.codec`)

```ts
// ITU-T T.82 (JBIG-1) band encode & decode
const jbig = sdk.codec.t82EncodeBand(
  plane.packedBits,
  plane.alignedWidth,
  plane.rows,
  T82Options.Default
);
const decodedBits = sdk.codec.t82DecodeBand(
  jbig,
  plane.alignedWidth,
  plane.rows,
  T82Options.Default
);

// LZO1X compression & decompression
const compressed = sdk.codec.lzo1xCompress(rgb);
const restored = sdk.codec.lzo1xDecompress(compressed, rgb.length);
```

### 5. Sublimation (`sdk.sublimation`)

```ts
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
const ymc = sdk.sublimation.encodeYmc(rgbaBytes, width, height);

// Encode K, O, S, W ribbon planes
const kPlane = sdk.sublimation.encodeKPlane(mono, width, height);
const spec = {
  printSide: 0,
  width,
  height,
  ribbonType: 0,
  printMode: 0,
};
const oPlane = sdk.sublimation.encodeOPlane(spec);
const sPlane = sdk.sublimation.encodeSPlane(mono, spec);
const wPlane = sdk.sublimation.encodeWPlane(mono, spec);
```

### 6. Thermal (`sdk.thermal`)

```ts
// Reusable thermal engine handle
const engine = sdk.thermal.createEngine(dstIccBytes, {
  fitEnabled: true,
  frameWidth: 640,
  frameHeight: 1024,
  sharpenEnabled: true,
  lutEnabled: true,
});

const planes = engine.run(rgb, width, height);

// Or convert RGBA8 directly with explicit stride & PixelFormat
const planesFromRgba = engine.runEx(rgbaBytes, width, height, width * 4, PixelFormat.RGBA8);
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `variant` | `moxcms` | ICC engine variant (Node.js native): `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `registry` | GitHub Releases | Custom mirror base URL for prebuilt binaries & WASM |
| `COLOROCKET_LIB_PATH` / `libPath` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |
| `COLOROCKET_CACHE_DIR` / `cacheDir` | OS cache dir | Local cache directory for downloaded native binaries |
| `preferWasm` | `false` | Force WebAssembly backend even when `koffi` is installed in Node.js |

## License

[MIT](LICENSE)
