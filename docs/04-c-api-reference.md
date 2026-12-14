# 04 — C ABI Reference (`colorful_*`, ABI v2)

Header: [`c/include/colorful/colorful.h`](../c/include/colorful/colorful.h)

## Status Codes

| Constant | Value | Meaning |
|---|---|---|
| `COLORFUL_OK` | `0` | Success |
| `COLORFUL_E_ARG` | `1` | Invalid argument, null pointer, or ABI/`struct_size` mismatch |
| `COLORFUL_E_BUFFER` | `2` | Output buffer is null or smaller than required |
| `COLORFUL_E_CONFIG` | `3` | Profile / LUT loading or ICC transform creation error |
| `COLORFUL_E_RUN` | `4` | Runtime execution error |
| `COLORFUL_E_IO` | `5` | File or module directory I/O error |
| `COLORFUL_E_CODEC` | `6` | Print compression codec (T.82 / LZO1X) error |

## Pixel Formats (`colorful_thermal_run_ex`)

| Constant | Value | Bytes/pixel |
|---|---|---|
| `COLORFUL_PIXEL_RGB8` | `0` | 3 (R, G, B) |
| `COLORFUL_PIXEL_RGBA8` | `1` | 4 (R, G, B, A — alpha ignored) |
| `COLORFUL_PIXEL_BGRA8` | `2` | 4 (B, G, R, A — alpha ignored) |
| `COLORFUL_PIXEL_RGBX8` | `3` | 4 (R, G, B, X — padding ignored) |

## ICC Backends (`colorful_thermal_create_with_backend` / `colorful_icc_*`)

| Constant | Value | Behavior |
|---|---|---|
| `COLORFUL_BACKEND_DEFAULT` | `0` | Compiled default backend (`moxcms`) |
| `COLORFUL_BACKEND_MOXCMS` | `1` | Pure-Rust `moxcms` backend (with Adobe BPC) |
| `COLORFUL_BACKEND_LCMS2` | `2` | Little CMS 2 backend |

## Exported Function Groups (42 Symbols)

1. **Core / Memory (5)**: `colorful_version`, `colorful_last_error`, `colorful_last_error_code`, `colorful_module_dir`, `colorful_buffer_free`
2. **General ICC (`colorful_icc_*`, 3)**: `colorful_icc_probe`, `colorful_icc_transform_rgba`, `colorful_icc_cmy_to_srgb_preview`
3. **General Image & Geometry (`colorful_img_*`, 8)**: `colorful_img_rgba_to_rgb_white`, `colorful_img_rgb_to_cmyk_planes`, `colorful_img_rgb_to_cmy_planes`, `colorful_img_rgb_to_mono_darkness`, `colorful_img_vertical_line_beautify`, `colorful_img_canvas_geometry`, `colorful_img_exif_orientation`, `colorful_img_apply_orientation`
4. **Halftoning & Bit Packing (`colorful_halftone_*`, 4)**: `colorful_halftone_dither`, `colorful_halftone_dither_strip`, `colorful_halftone_pack_bits_msb`, `colorful_halftone_unpack_bits_msb`
5. **Print Compression Codecs (`colorful_codec_*`, 4)**: `colorful_codec_t82_encode_band`, `colorful_codec_t82_decode_band`, `colorful_codec_lzo1x_compress`, `colorful_codec_lzo1x_decompress`
6. **Sublimation Ribbon Planes (`colorful_sublim_*`, 5)**: `colorful_sublim_encode_ymc`, `colorful_sublim_encode_k_plane`, `colorful_sublim_encode_o_plane`, `colorful_sublim_encode_s_plane`, `colorful_sublim_encode_w_plane`
7. **Thermal `rgb2cmy` Pipeline (`colorful_thermal_*`, 13)**: `colorful_thermal_options_init`, `colorful_thermal_options_init_ex`, `colorful_thermal_create`, `colorful_thermal_create_ex`, `colorful_thermal_create_with_backend`, `colorful_thermal_destroy`, `colorful_thermal_describe`, `colorful_thermal_notes`, `colorful_thermal_out_size`, `colorful_thermal_run`, `colorful_thermal_run_ex`, `colorful_thermal_preview`, `colorful_thermal_convert`
