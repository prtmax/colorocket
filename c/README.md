# Colorocket for C / C++

High-performance C11 / C++ SDK for print color management, image processing, halftoning, compression codecs, dye-sublimation, and thermal printing — providing a single stable C ABI header (`colorocket/colorocket.h`) and CMake integration.

## What It Does

`libcolorocket` exposes 42 C ABI symbols organized into 6 isolated modules:

| Module | Prefix | Capabilities |
|---|---|---|
| **Color** | `colorocket_icc_*` | ICC profile inspection (`colorocket_icc_probe`), RGBA8 ICC transforms with BPC (`colorocket_icc_transform_rgba`), reverse CMY-to-sRGB proofing (`colorocket_icc_cmy_to_srgb_preview`) |
| **Image** | `colorocket_img_*` | Alpha white compositing, RGB-to-CMYK/CMY/monochrome splitting, vertical line beautification, N-up print canvas geometry, EXIF orientation extraction & rotation |
| **Halftone** | `colorocket_halftone_*` | 7 dithering algorithms (full-frame & streaming strip), MSB-first 1-bit packing & unpacking |
| **Codec** | `colorocket_codec_*` | ITU-T T.82 (JBIG-1) band encode/decode, LZO1X compress/decompress |
| **Sublimation** | `colorocket_sublim_*` | Dye-sublimation Y/M/C column-major planes and K/O/S/W ribbon plane encoders |
| **Thermal** | `colorocket_thermal_*` | End-to-end `rgb2cmy` thermal print pipeline (fit, unsharp mask, ICC, LUT linearization, 7-tap thermal history) & reverse sRGB preview |

## Supported Platforms & Capabilities

| Platform | Architectures | Library Artifact | Capabilities & Integration |
|---|---|---|---|
| **Linux** | `x86_64`, `aarch64`, `armv7` | `libcolorocket.so` | CMake `colorocket::colorocket` target, optional auto-fetch (`-DCOLOROCKET_FETCH_PREBUILT=ON`) |
| **macOS** | `arm64`, `x86_64` (Universal) | `libcolorocket.dylib` | Universal binary, CMake `colorocket::colorocket` target |
| **Windows** | `x86_64`, `x86`, `aarch64` | `colorocket.dll` + `.lib` | MSVC / MinGW compatible C ABI, CMake `IMPORTED_IMPLIB` wired automatically |
| **iOS** | `arm64` (Device & Sim), `x86_64` (Sim) | `Colorocket.xcframework` | Link static/dynamic XCFramework with `colorocket/colorocket.h` |
| **Android** | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86` | `libcolorocket.so` | 16 KB page-aligned NDK `.so` |
| **HarmonyOS / OpenHarmony** | `arm64-v8a`, `x86_64` | `libcolorocket.so` | Native OHOS NDK `.so` |

## Installation (CMake)

Add `c/` as a subdirectory (or via `FetchContent`) and link against `colorocket::colorocket`:

```cmake
set(COLOROCKET_FETCH_PREBUILT ON CACHE BOOL "" FORCE)
add_subdirectory(path/to/colorocket/c)

add_executable(my_printer_app main.c)
target_link_libraries(my_printer_app PRIVATE colorocket::colorocket)
```

Or build the bundled example directly:

```bash
cmake -S c -B build -DCOLOROCKET_FETCH_PREBUILT=ON
cmake --build build
./build/use_colorocket
```

If you already have `libcolorocket` locally, pass `-DCOLOROCKET_LIB_DIR=/path/to/lib` instead of `COLOROCKET_FETCH_PREBUILT=ON`.

## Usage

### Initialization & Error Handling

```c
#include "colorocket/colorocket.h"
#include <stdio.h>
#include <stdlib.h>

printf("Colorocket native version: %s\n", colorocket_version());
// Every API returns COLOROCKET_OK (0) on success; call colorocket_last_error() on failure.
// Library-allocated buffers (colorocket_buffer) must be freed via colorocket_buffer_free(&buf).
```

### 1. Color (`colorocket_icc_*`)

```c
// Inspect an ICC profile
colorocket_profile_info info;
int32_t rc = colorocket_icc_probe(dst_icc, dst_icc_len, COLOROCKET_BACKEND_DEFAULT, &info);

// Transform RGBA8 pixels from sRGB (NULL) to dst_icc, preserving alpha
rc = colorocket_icc_transform_rgba(
    NULL, 0, dst_icc, dst_icc_len,
    rgba_in, width, height,
    COLOROCKET_INTENT_PERCEPTUAL, 1, COLOROCKET_BACKEND_DEFAULT,
    rgba_out, (size_t)width * height * 4);

// Reverse-transform planar CMY into sRGB RGB8 preview
char method[64];
rc = colorocket_icc_cmy_to_srgb_preview(
    dst_icc, dst_icc_len, c_plane, m_plane, y_plane, width, height,
    COLOROCKET_BACKEND_DEFAULT, rgb_out, (size_t)width * height * 3,
    method, sizeof(method));
```

### 2. Image (`colorocket_img_*`)

```c
// Composite RGBA8 onto white background -> RGB8
rc = colorocket_img_rgba_to_rgb_white(rgba_in, (size_t)width * height, rgb_out, (size_t)width * height * 3);

// Convert RGB8 to 8-bit monochrome darkness plane
rc = colorocket_img_rgb_to_mono_darkness(rgb_out, width, height, mono, (size_t)width * height);

// Compute N-up print canvas layout
colorocket_canvas_geometry_request req = {0};
req.paper_width_mm = 210.0;
req.paper_height_mm = 297.0;
req.dpi_x = 300;
req.dpi_y = 300;
req.nup = 2;
colorocket_canvas_geometry geom;
rc = colorocket_img_canvas_geometry(&req, &geom);

// Extract & apply EXIF orientation
int32_t orientation = 1, out_w = 0, out_h = 0;
rc = colorocket_img_exif_orientation(jpeg_bytes, jpeg_len, &orientation);
rc = colorocket_img_apply_orientation(rgb_out, (int32_t)width, (int32_t)height, orientation,
                                      rotated_rgb, (size_t)width * height * 3, &out_w, &out_h);
```

### 3. Halftone (`colorocket_halftone_*`)

```c
// Full-frame dithering
rc = colorocket_halftone_dither(
    COLOROCKET_DITHER_FLOYD_STEINBERG, mono, width, height, 1, 128,
    dithered, (size_t)width * height);

// Pack 8-bit grayscale into MSB-first 1-bit plane & unpack back
colorocket_packed_bit_plane plane = {0};
rc = colorocket_halftone_pack_bits_msb(dithered, width, height, 128, &plane);
rc = colorocket_halftone_unpack_bits_msb(&plane, width, unpacked, (size_t)width * height);
// Free plane.packed_bits when done:
// colorocket_buffer_free(&plane.packed_bits);
```

### 4. Codec (`colorocket_codec_*`)

```c
// ITU-T T.82 (JBIG-1) band encode & decode
colorocket_buffer jbig = {NULL, 0};
rc = colorocket_codec_t82_encode_band(
    plane.packed_bits.data, plane.packed_bits.len,
    plane.aligned_width, plane.rows, COLOROCKET_T82_DEFAULT, &jbig);

rc = colorocket_codec_t82_decode_band(
    jbig.data, jbig.len, plane.aligned_width, plane.rows,
    COLOROCKET_T82_DEFAULT, decoded_bits, plane.packed_bits.len);
colorocket_buffer_free(&jbig);
colorocket_buffer_free(&plane.packed_bits);

// LZO1X compression & decompression
colorocket_buffer lzo = {NULL, 0};
rc = colorocket_codec_lzo1x_compress(rgb_out, rgb_len, &lzo);
rc = colorocket_codec_lzo1x_decompress(lzo.data, lzo.len, rgb_len, restored, rgb_len);
colorocket_buffer_free(&lzo);
```

### 5. Sublimation (`colorocket_sublim_*`)

```c
// Encode RGBA8 into column-major dye-sublimation Y/M/C planes
rc = colorocket_sublim_encode_ymc(rgba_in, width, height, y_plane, m_plane, c_plane, (size_t)width * height);

// Encode K, O, S, W ribbon planes
colorocket_buffer k_buf = {NULL, 0};
rc = colorocket_sublim_encode_k_plane(mono, width, height, &k_buf);
colorocket_buffer_free(&k_buf);

colorocket_ribbon_plane_spec spec = {0, width, height, 0, 0, 0};
colorocket_buffer o_buf = {NULL, 0};
rc = colorocket_sublim_encode_o_plane(&spec, &o_buf);
colorocket_buffer_free(&o_buf);
```

### 6. Thermal (`colorocket_thermal_*`)

```c
colorocket_thermal_options opt;
colorocket_thermal_options_init(&opt);
opt.fit_enabled = 1;
opt.frame_width = 640;
opt.frame_height = 1024;
opt.sharpen_enabled = 1;
opt.lut_enabled = 1;

colorocket_thermal_engine *engine = NULL;
rc = colorocket_thermal_create_with_backend(
    &opt, NULL, 0, dst_icc, dst_icc_len, COLOROCKET_BACKEND_DEFAULT, &engine);

int32_t out_w = 0, out_h = 0;
colorocket_thermal_out_size(engine, (int32_t)width, (int32_t)height, &out_w, &out_h);

size_t out_bytes = (size_t)out_w * (size_t)out_h * 3;
uint8_t *planes = (uint8_t *)malloc(out_bytes);
rc = colorocket_thermal_run(engine, rgb_out, (int32_t)width, (int32_t)height,
                            planes, out_bytes, &out_w, &out_h);

// Optional reverse sRGB preview
uint8_t *proof_rgb = (uint8_t *)malloc(out_bytes);
char proof_method[64];
rc = colorocket_thermal_preview(engine, planes, out_w, out_h,
                                proof_rgb, out_bytes, proof_method, sizeof(proof_method));

free(proof_rgb);
free(planes);
colorocket_thermal_destroy(engine);
```

See [examples/use_colorocket.c](examples/use_colorocket.c) for a complete runnable program.

## Configuration (CMake & Environment)

| CMake Cache / Environment Variable | Default | Description |
|---|---|---|
| `COLOROCKET_FETCH_PREBUILT` | `OFF` | Set `ON` to auto-download prebuilt `libcolorocket` during CMake configure |
| `COLOROCKET_VARIANT` | `moxcms` | ICC engine variant: `moxcms`, `lcms2`, or `dual` |
| `COLOROCKET_REGISTRY` | GitHub Releases | Custom mirror base URL for prebuilt binaries |
| `COLOROCKET_LIB_DIR` | — | Local directory containing `libcolorocket` (`.so` / `.dylib` / `.dll` / `.lib`) |

## License

MIT
