# colorocket SDK Integration Guide

`colorocket` converts an input RGB/RGBA/BGRA/RGBX image into device-ready planar 8-bit thermal head drive values:

```
Camera / Album / File
      │  (1) Decode — Host responsibility (BitmapFactory, ImageIO, PIL, etc.)
      ▼
  RGB8 / RGBA8 / BGRA8 / RGBX8 pixels + row stride
      │  (2) libcolorocket (colorocket_* C ABI)
      │      Geometry Fit → USM Sharpen → ICC (RGB→CMY) → LUT Linearization → Thermal History
      ▼
  3 contiguous planes (default 640 × 1024, Y / M / C order, 8-bit per dot)
      │  (3) Transport — Host responsibility (USB / BLE / Wi-Fi / SPI)
      ▼
  Printer Firmware (bitplane expansion, pulse width modulation, paper feed)
```

## Reading Order by Role

| Role | Start Here | Next |
|---|---|---|
| Firmware / Driver | [01 Data Contract](01-data-contract.md) | [04 C API Reference](04-c-api-reference.md) |
| Mobile App (iOS / Android) | [02 Mobile App Integration](02-mobile-app.md) | [04 C API Reference](04-c-api-reference.md) |
| Desktop / Backend (C, Python, Go, C#) | [03 PC Integration](03-pc-integration.md) | [04 C API Reference](04-c-api-reference.md) |

## ICC Variants

Releases provide three prebuilt native library variants with identical C ABI (`colorocket_*`):

- **`moxcms`**: Pure-Rust ICC engine with Adobe BPC. Smallest binary, default for mobile & WASM.
- **`lcms2`**: LittleCMS 2 backend for strict legacy parity.
- **`dual`**: Both `moxcms` and `lcms2` linked in; choose at runtime via `colorocket_thermal_create_with_backend()`.

## Versioning & ABI Compatibility

- Library version: `1.2.0` (`colorocket_version()`)
- C ABI version: `1` (`COLOROCKET_ABI_VERSION`)
- `colorocket_options` uses `struct_size` + `abi_version` prefix reading. Always initialize with `colorocket_options_init(&opt)` rather than `memset(0)`.
