# Colorocket Integration Guide

Colorocket provides a unified print-compute pipeline across 6 isolated modules (`color`, `image`, `halftone`, `codec`, `sublimation`, and `thermal`).

## Reading Order by Role

| Role | Start Here | Next |
|---|---|---|
| Firmware / Driver | [01 Data Contract](01-data-contract.md) | [04 C API Reference](04-c-api-reference.md) |
| Mobile App (iOS / Android) | [02 Mobile App Integration](02-mobile-app.md) | [04 C API Reference](04-c-api-reference.md) |
| Desktop / Backend (C, Python, Go, C#) | [03 PC Integration](03-pc-integration.md) | [04 C API Reference](04-c-api-reference.md) |

## ICC Engine Variants

| Variant | Description |
|---|---|
| **`moxcms`** | Pure-Rust ICC engine with Adobe BPC (default for mobile & Web) |
| **`lcms2`** | LittleCMS 2 backend for strict legacy parity |
| **`dual`** | Both `moxcms` and `lcms2` available for runtime selection |

## Versioning

- SDK & Runtime version: `2.0.3` (`colorocket_version()`)
- C ABI version: `2` (`COLOROCKET_ABI_VERSION`)
