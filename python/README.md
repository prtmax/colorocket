# Colorocket for Python

High-performance Python SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing.

## What It Does

`Colorocket` exposes a unified handle with 6 isolated modules:

| Module | Capabilities |
|---|---|
| **`color`** | ICC profile inspection (`probe_profile`), RGBA8 ICC color transforms with Black Point Compensation (`icc_transform_rgba`), reverse CMY-to-sRGB proofing (`cmy_to_srgb_preview`) |
| **`image`** | Alpha compositing onto white (`rgba_to_rgb_white`), RGB-to-CMYK/CMY/monochrome splitting, vertical black-line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **`halftone`** | 7 dithering algorithms (full-frame `dither` & streaming strip `dither_strip`), MSB-first 1-bit packing & unpacking (`pack_bits_msb`, `unpack_bits_msb`) |
| **`codec`** | ITU-T T.82 (JBIG-1) band encode/decode (`t82_encode_band`, `t82_decode_band`), LZO1X compress/decompress (`lzo1x_compress`, `lzo1x_decompress`) |
| **`sublimation`** | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders (`encode_ymc`, `encode_k_plane`, `encode_o_plane`, `encode_s_plane`, `encode_w_plane`) |
| **`thermal`** | End-to-end `rgb2cmy` thermal print pipeline (geometry fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview (`create_engine`, `convert`) |

## Supported Platforms & Capabilities

| Platform | Architectures | Runtime Mode | Capabilities & Integration |
|---|---|---|---|
| **Linux** | `x86_64`, `aarch64`, `armv7` | Native (`ctypes`) | Zero external dependencies (stdlib only), SHA-256 verified auto-download & caching, CLI prefetch (`python -m colorocket fetch`) |
| **macOS** | `arm64`, `x86_64` (Universal) | Native (`ctypes`) | Zero external dependencies (stdlib only), Universal `.dylib`, SHA-256 verified auto-download & caching |
| **Windows** | `x86_64`, `x86`, `aarch64` | Native (`ctypes`) | Zero external dependencies (stdlib only), SHA-256 verified auto-download & caching |

Requires Python `>=3.9`. Accepts `bytes`, `bytearray`, or `memoryview` for all pixel and buffer inputs.

## Installation

```bash
pip install colorocket
```

Optionally pre-download and cache the verified native library ahead of time:

```bash
python3 -m colorocket fetch
```

## Usage

### Initialization

```python
from colorocket import (
    CanvasGeometryRequest,
    Colorocket,
    DitherAlgorithm,
    IccIntent,
    RibbonPlaneSpec,
    T82Options,
    ThermalOptions,
)

# Set auto_download=True (or COLOROCKET_AUTO_DOWNLOAD=1) to fetch & cache automatically
sdk = Colorocket.open(auto_download=True)
print("Colorocket native version:", sdk.version())
```

### 1. Color (`sdk.color`)

```python
# Inspect an ICC profile
info = sdk.color.probe_profile(dst_icc_bytes)
print(f"{info.description} ({info.colorspace}, {info.channels}ch)")

# Transform RGBA8 pixels from sRGB (src_icc=None) to dst_icc, preserving alpha
transformed = sdk.color.icc_transform_rgba(
    rgba_bytes,
    width,
    height,
    dst_icc_bytes,
    intent=IccIntent.PERCEPTUAL,
    bpc=True,
)

# Reverse-transform planar CMY into sRGB RGB8 preview
preview = sdk.color.cmy_to_srgb_preview(
    c_plane, m_plane, y_plane, width, height, dst_icc=dst_icc_bytes
)
print("Preview method:", preview.method)
```

### 2. Image (`sdk.image`)

```python
# Composite RGBA8 onto white background -> RGB8
rgb = sdk.image.rgba_to_rgb_white(rgba_bytes, width * height)

# Separate RGB8 into CMYK, CMY, or monochrome darkness
cmyk = sdk.image.rgb_to_cmyk_planes(rgb, width, height)
cmy = sdk.image.rgb_to_cmy_planes(rgb, width, height)
mono = sdk.image.rgb_to_mono_darkness(rgb, width, height)

# Thicken isolated 1-pixel vertical opaque black lines in RGBA8
beautified = sdk.image.vertical_line_beautify(rgba_bytes, width, height)

# Compute N-up print canvas layout
geom = sdk.image.compute_canvas_geometry(
    CanvasGeometryRequest(
        paper_width_mm=210.0,
        paper_height_mm=297.0,
        dpi_x=300,
        dpi_y=300,
        nup=2,
    )
)
print(f"Page: {geom.page_width_px}x{geom.page_height_px}, slots: {len(geom.slot_rects)}")

# Extract & apply EXIF orientation
orientation = sdk.image.exif_orientation(jpeg_bytes)
rotated_rgb, out_w, out_h = sdk.image.apply_orientation(rgb, width, height, orientation)
```

### 3. Halftone (`sdk.halftone`)

```python
# Full-frame dithering
dithered = sdk.halftone.dither(
    DitherAlgorithm.FLOYD_STEINBERG,
    mono,
    width,
    height,
    channels=1,
    threshold=128,
)

# Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
plane = sdk.halftone.pack_bits_msb(dithered, width, height, threshold=128)
unpacked = sdk.halftone.unpack_bits_msb(plane, width)
```

### 4. Codec (`sdk.codec`)

```python
# ITU-T T.82 (JBIG-1) band encode & decode
jbig = sdk.codec.t82_encode_band(
    plane.packed_bits,
    plane.aligned_width,
    plane.rows,
    options=T82Options.DEFAULT,
)
decoded_bits = sdk.codec.t82_decode_band(
    jbig,
    plane.aligned_width,
    plane.rows,
    options=T82Options.DEFAULT,
)

# LZO1X compression & decompression
compressed = sdk.codec.lzo1x_compress(rgb)
restored = sdk.codec.lzo1x_decompress(compressed, len(rgb))
```

### 5. Sublimation (`sdk.sublimation`)

```python
# Encode RGBA8 into column-major dye-sublimation Y/M/C planes
ymc = sdk.sublimation.encode_ymc(rgba_bytes, width, height)

# Encode K, O, S, W ribbon planes
k_plane = sdk.sublimation.encode_k_plane(mono, width, height)
spec = RibbonPlaneSpec(
    print_side=0,
    width=width,
    height=height,
    ribbon_type=0,
    print_mode=0,
)
o_plane = sdk.sublimation.encode_o_plane(spec)
s_plane = sdk.sublimation.encode_s_plane(mono, spec)
w_plane = sdk.sublimation.encode_w_plane(mono, spec)
```

### 6. Thermal (`sdk.thermal`)

```python
opts = ThermalOptions(
    fit_enabled=True,
    frame_width=640,
    frame_height=1024,
    sharpen_enabled=True,
    lut_enabled=True,
)

with sdk.thermal.create_engine(opts, dst_icc=dst_icc_bytes) as engine:
    result = engine.run(rgb, width, height)
    proof = engine.preview(result)
    print(f"Thermal output: {result.width}x{result.height}, proof: {proof.method}")
```

## Configuration

| Option / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_VARIANT` / `variant` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` / `registry` | GitHub Releases | Custom mirror base URL for prebuilt binaries |
| `COLOROCKET_AUTO_DOWNLOAD` / `auto_download` | `0` / `False` | Enable automatic download & SHA-256 verification |
| `COLOROCKET_LIB_PATH` / `lib_path` | Auto-discovered | Explicit path to `libcolorocket.so` / `.dylib` / `.dll` |
| `COLOROCKET_LIB_DIR` | — | Directory containing prebuilt shared libraries |
| `COLOROCKET_CACHE_DIR` / `cache_dir` | OS cache dir | Local cache directory for downloaded artifacts |

## License

[MIT](LICENSE)
