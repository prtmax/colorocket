# Colorocket for Rust

High-performance Rust SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing — supporting both **Native (`libloading`)** and **WebAssembly (`wasm32`)** targets.

## What It Does

`Colorocket` exposes a safe, idiomatic handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color()`** | ICC profile inspection (`probe_profile`), RGBA8 ICC color transforms with Black Point Compensation (`icc_transform_rgba`), reverse CMY-to-sRGB proofing (`cmy_to_srgb_preview`) |
| **`image()`** | Alpha compositing onto white (`rgba_to_rgb_white`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`halftone()`** | 7 dithering algorithms (full-frame `dither` & streaming strip `dither_strip`), MSB-first 1-bit packing & unpacking (`pack_bits_msb`, `unpack_bits_msb`) |
| **`codec()`** | ITU-T T.82 (JBIG-1) band encode/decode (`t82_encode_band`, `t82_decode_band`), LZO1X compress/decompress (`lzo1x_compress`, `lzo1x_decompress`) |
| **`sublimation()`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encode_ymc`, `encode_k_plane`, `encode_o_plane`, `encode_s_plane`, `encode_w_plane`) |
| **`thermal()`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`create_engine`, `create_engine_ex`, `convert`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Linux** | `x86_64`, `aarch64`, `armv7` | Native (`libloading`) | Dynamic runtime loading, SHA-256 verified auto-download & caching, `Clone`-able handle (`Arc`), RAII `ThermalEngine` (`Send + Drop`) |
| **macOS** | `arm64`, `x86_64` (Universal) | Native (`libloading`) | Universal `.dylib`, SHA-256 verified auto-download & caching, `Clone`-able handle, RAII `ThermalEngine` |
| **Windows** | `x86_64`, `x86`, `aarch64` | Native (`libloading`) | Dynamic `.dll` loading, SHA-256 verified auto-download & caching, `Clone`-able handle, RAII `ThermalEngine` |
| **Web (WASM)** | `wasm32-unknown-unknown` | WebAssembly (`wasm-bindgen` / `js-sys`) | Bridges to `colorocket_wasm.wasm` for Leptos, Yew, and Dioxus apps |

## Installation

```bash
cargo add colorocket
```

Or add to `Cargo.toml`:

```toml
[dependencies]
colorocket = "2.0.5"
```

## Usage

### Initialization

```rust
use colorocket::{
    CanvasGeometryRequest, Colorocket, Config, DitherAlgorithm, IccBackend, IccIntent,
    RibbonPlaneSpec, T82Options,
};

fn main() -> colorocket::Result<()> {
    // Auto-resolves local library or downloads, SHA-256 verifies, and caches it
    let sdk = Colorocket::open(Config::default())?;
    println!("Colorocket native version: {}", sdk.version());
    Ok(())
}
```

### 1. Color (`sdk.color()`)

```rust
// Inspect an ICC profile
let info = sdk.color().probe_profile(&dst_icc, IccBackend::Default)?;
println!("{} ({}, {}ch)", info.description, info.colorspace, info.channels);

// Transform RGBA8 pixels from sRGB (None) to dst_icc, preserving alpha
let transformed = sdk.color().icc_transform_rgba(
    None,
    &dst_icc,
    &rgba_bytes,
    width,
    height,
    IccIntent::Perceptual,
    true,
    IccBackend::Default,
)?;

// Reverse-transform planar CMY into sRGB RGB8 preview
let preview = sdk.color().cmy_to_srgb_preview(Some(&dst_icc), &cmy_planes, IccBackend::Default)?;
println!("Preview method: {}", preview.method);
```

### 2. Image (`sdk.image()`)

```rust
// Composite RGBA8 onto white background -> RGB8
let rgb = sdk.image().rgba_to_rgb_white(&rgba_bytes, (width * height) as usize)?;

// Separate RGB8 into CMYK, CMY, or monochrome darkness
let cmyk = sdk.image().rgb_to_cmyk_planes(&rgb, width, height)?;
let cmy = sdk.image().rgb_to_cmy_planes(&rgb, width, height)?;
let mono = sdk.image().rgb_to_mono_darkness(&rgb, width, height)?;

// Thicken isolated 1-pixel vertical opaque black lines in RGBA8
let beautified = sdk.image().vertical_line_beautify(&rgba_bytes, width, height)?;

// Compute N-up print canvas layout
let geom = sdk.image().compute_canvas_geometry(&CanvasGeometryRequest {
    paper_width_mm: 210.0,
    paper_height_mm: 297.0,
    dpi_x: 300,
    dpi_y: 300,
    nup: 2,
    ..Default::default()
})?;
println!("Page: {}x{}, slots: {}", geom.page_width_px, geom.page_height_px, geom.slot_rects.len());

// Extract & apply EXIF orientation
let orientation = sdk.image().exif_orientation(&jpeg_bytes)?;
let oriented = sdk.image().apply_orientation(&rgb, width, height, orientation)?;
```

### 3. Halftone (`sdk.halftone()`)

```rust
// Full-frame dithering
let dithered = sdk.halftone().dither(
    DitherAlgorithm::FloydSteinberg,
    &mono,
    width,
    height,
    1,
    128,
)?;

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
let plane = sdk.halftone().pack_bits_msb(&dithered, width, height, 128)?;
let unpacked = sdk.halftone().unpack_bits_msb(&plane, width)?;
```

### 4. Codec (`sdk.codec()`)

```rust
// ITU-T T.82 (JBIG-1) band encode & decode
let jbig = sdk.codec().t82_encode_band(
    &plane.packed_bits,
    plane.aligned_width,
    plane.rows,
    T82Options::DEFAULT,
)?;
let decoded_bits = sdk.codec().t82_decode_band(
    &jbig,
    plane.aligned_width,
    plane.rows,
    T82Options::DEFAULT,
)?;

// LZO1X compression & decompression
let compressed = sdk.codec().lzo1x_compress(&rgb)?;
let restored = sdk.codec().lzo1x_decompress(&compressed, rgb.len())?;
```

### 5. Sublimation (`sdk.sublimation()`)

```rust
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
let ymc = sdk.sublimation().encode_ymc(&rgba_bytes, width, height)?;

// Encode K, O, S, W ribbon planes
let k_plane = sdk.sublimation().encode_k_plane(&mono, width, height)?;
let spec = RibbonPlaneSpec {
    print_side: 0,
    width,
    height,
    ribbon_type: 0,
    print_mode: 0,
    half_offset: 0,
};
let o_plane = sdk.sublimation().encode_o_plane(&spec)?;
let s_plane = sdk.sublimation().encode_s_plane(&mono, &spec)?;
let w_plane = sdk.sublimation().encode_w_plane(&mono, &spec)?;
```

### 6. Thermal (`sdk.thermal()`)

```rust
let mut opts = sdk.thermal().default_options();
opts.fit_enabled = true;
opts.frame_width = 640;
opts.frame_height = 1024;
opts.sharpen_enabled = true;
opts.lut_enabled = true;

// RAII ThermalEngine automatically frees native resources on drop
let mut engine = sdk.thermal().create_engine_ex(&opts, None, Some(&dst_icc))?;
let result = engine.run(&rgb, width, height)?;
let proof = engine.preview(&result.planes, result.width, result.height)?;
println!("Thermal output: {}x{}, proof: {}", result.width, result.height, proof.method);
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `Config::variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `Config::registry` | GitHub Releases | Custom mirror base URL for prebuilt binaries |
| `COLOROCKET_LIB_PATH` / `Config::lib_path` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |
| `COLOROCKET_LIB_DIR` / `Config::lib_dir` | — | Directory containing prebuilt shared libraries |
| `COLOROCKET_CACHE_DIR` / `Config::cache_dir` | OS cache dir | Local cache directory for downloaded artifacts |

## License

[MIT](LICENSE)
