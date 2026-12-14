# 04 — C ABI Reference (`colorocket_*`, ABI v2)

Header: [`c/include/colorocket/colorocket.h`](../c/include/colorocket/colorocket.h)

## Status Codes

| Constant | Value | Meaning |
|---|---|---|
| `COLOROCKET_OK` | `0` | Success |
| `COLOROCKET_E_ARG` | `1` | Invalid argument, null pointer, or ABI/`struct_size` mismatch |
| `COLOROCKET_E_BUFFER` | `2` | Output buffer is null or smaller than required |
| `COLOROCKET_E_CONFIG` | `3` | Profile / LUT loading or ICC transform creation error |
| `COLOROCKET_E_RUN` | `4` | Runtime execution error |
| `COLOROCKET_E_IO` | `5` | File or module directory I/O error |
| `COLOROCKET_E_CODEC` | `6` | Print compression codec (T.82 / LZO1X) error |

## Pixel Formats (`colorocket_thermal_run_ex`)

| Constant | Value | Bytes/pixel |
|---|---|---|
| `COLOROCKET_PIXEL_RGB8` | `0` | 3 (R, G, B) |
| `COLOROCKET_PIXEL_RGBA8` | `1` | 4 (R, G, B, A — alpha ignored) |
| `COLOROCKET_PIXEL_BGRA8` | `2` | 4 (B, G, R, A — alpha ignored) |
| `COLOROCKET_PIXEL_RGBX8` | `3` | 4 (R, G, B, X — padding ignored) |

## ICC Backends (`colorocket_thermal_create_with_backend` / `colorocket_icc_*`)

| Constant | Value | Behavior |
|---|---|---|
| `COLOROCKET_BACKEND_DEFAULT` | `0` | Compiled default backend (`moxcms`) |
| `COLOROCKET_BACKEND_MOXCMS` | `1` | Pure-Rust `moxcms` backend (with Adobe BPC) |
| `COLOROCKET_BACKEND_LCMS2` | `2` | Little CMS 2 backend |

## Exported Function Groups (42 Symbols)

1. **Core / Memory (5)**: `colorocket_version`, `colorocket_last_error`, `colorocket_last_error_code`, `colorocket_module_dir`, `colorocket_buffer_free`
2. **General ICC (`colorocket_icc_*`, 3)**: `colorocket_icc_probe`, `colorocket_icc_transform_rgba`, `colorocket_icc_cmy_to_srgb_preview`
3. **General Image & Geometry (`colorocket_img_*`, 8)**: `colorocket_img_rgba_to_rgb_white`, `colorocket_img_rgb_to_cmyk_planes`, `colorocket_img_rgb_to_cmy_planes`, `colorocket_img_rgb_to_mono_darkness`, `colorocket_img_vertical_line_beautify`, `colorocket_img_canvas_geometry`, `colorocket_img_exif_orientation`, `colorocket_img_apply_orientation`
4. **Halftoning & Bit Packing (`colorocket_halftone_*`, 4)**: `colorocket_halftone_dither`, `colorocket_halftone_dither_strip`, `colorocket_halftone_pack_bits_msb`, `colorocket_halftone_unpack_bits_msb`
5. **Print Compression Codecs (`colorocket_codec_*`, 4)**: `colorocket_codec_t82_encode_band`, `colorocket_codec_t82_decode_band`, `colorocket_codec_lzo1x_compress`, `colorocket_codec_lzo1x_decompress`
6. **Sublimation Ribbon Planes (`colorocket_sublim_*`, 5)**: `colorocket_sublim_encode_ymc`, `colorocket_sublim_encode_k_plane`, `colorocket_sublim_encode_o_plane`, `colorocket_sublim_encode_s_plane`, `colorocket_sublim_encode_w_plane`
7. **Thermal `rgb2cmy` Pipeline (`colorocket_thermal_*`, 13)**: `colorocket_thermal_options_init`, `colorocket_thermal_options_init_ex`, `colorocket_thermal_create`, `colorocket_thermal_create_ex`, `colorocket_thermal_create_with_backend`, `colorocket_thermal_destroy`, `colorocket_thermal_describe`, `colorocket_thermal_notes`, `colorocket_thermal_out_size`, `colorocket_thermal_run`, `colorocket_thermal_run_ex`, `colorocket_thermal_preview`, `colorocket_thermal_convert`
