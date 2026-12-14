# 01 — Output Data Contract (Firmware / Driver)

## 1. Value Semantics

Output bytes are **8-bit per-dot thermal drive values** (`0..255`), not RGB or raw CMYK percentages:

| Value | Meaning |
|---|---|
| `0` | No heating (zero energy / blank paper) |
| `255` | Maximum calibrated pulse width for that channel |
| `1..254` | Monotonically increasing energy levels |

Do **not** re-normalize channel peaks to `255` in firmware; channel saturation ceilings are already encoded in the linearization LUT.

## 2. Memory Layout

One frame consists of **3 contiguous planes**, tightly packed with no file header, no plane alignment padding, and no row stride padding:

```
Offset 0                  n                    2n                   3n
|------- Plane 0 -------|------- Plane 1 -------|------- Plane 2 -------|
                n = W * H (default 640 * 1024 = 655,360 bytes)
                Total frame = 3n = 1,966,080 bytes (1.875 MiB)
```

- Within each plane: row-major, row `y` starts at `plane + y * W`.
- Logical channels are `0 = C`, `1 = M`, `2 = Y`.
- Plane order is controlled by `options.channel_order`, defaulting to `{2, 1, 0}` (**Y, M, C**).
- Endianness: none (raw byte stream).

## 3. Pipeline Stages

```
Geometry Fit → USM Sharpen → ICC (sRGB → CMY) → Linearization LUT → Thermal History
```

- **Deterministic**: identical input + options always produce byte-for-byte identical output.
- **Causal thermal history**: only previous rows (`up3..up1`) and current row neighbors are used; no cross-frame state is retained.
- **Margins**: letterbox/pillarbox margins filled with `paper_rgb` (`255, 255, 255`) map to `0` across all 3 planes when using calibrated profiles (`cmy_device.icm`).

## 4. Verification Checklist

| Check | Expected |
|---|---|
| Plane pointers | `buf`, `buf + n`, `buf + 2n` in `channel_order` |
| Plane length | `n = W * H`, total `3n` |
| Blank margin pixels | `0` in all 3 planes |
| Determinism | Two consecutive runs on the same frame are byte-identical |
