//! WebAssembly (`wasm32`) JS interop bridge calling `colorocket_wasm.wasm`.
//!
//! Enables Rust Web applications (Leptos, Yew, Dioxus) to call the same
//! 6-namespace `Colorocket` API against an initialized `colorocket_wasm.wasm`
//! wasm-bindgen JS module attached on `globalThis.colorocketWasm` (or passed
//! directly via [`Colorocket::from_wasm_module`]).

use js_sys::{Array, Function, Int32Array, Reflect, Uint8Array};
use serde::{Deserialize, Serialize};
use wasm_bindgen::{JsCast, JsValue};

use crate::error::{Error, Result};
use crate::types::{
    CanvasGeometry, CanvasGeometryRequest, CanvasRect, CmyPlanes, CmykPlanes, Config,
    DitherAlgorithm, IccBackend, IccIntent, PackedBitPlane, PixelFormat, PreviewImage,
    RibbonPlaneSpec, T82Options, ThermalOptions, YmcPlanes,
};

pub const DEFAULT_REGISTRY: &str = "https://github.com/prtmax/colorocket/releases/download";
pub const DEFAULT_VARIANT: &str = "moxcms";
pub const DEFAULT_NATIVE_VERSION: &str = "2.0.2";
pub const DEFAULT_VERSION: &str = DEFAULT_NATIVE_VERSION;

fn js_err(v: JsValue) -> Error {
    let msg = v
        .as_string()
        .or_else(|| {
            Reflect::get(&v, &JsValue::from_str("message"))
                .ok()
                .and_then(|m| m.as_string())
        })
        .unwrap_or_else(|| format!("{v:?}"));
    Error::Wasm(msg)
}

fn call_js(mod_obj: &JsValue, name: &str, args: &[JsValue]) -> Result<JsValue> {
    let fval = Reflect::get(mod_obj, &JsValue::from_str(name)).map_err(js_err)?;
    let func = fval
        .dyn_into::<Function>()
        .map_err(|_| Error::Wasm(format!("colorocket_wasm export '{name}' is not a function")))?;
    let js_args = Array::new();
    for a in args {
        js_args.push(a);
    }
    func.apply(mod_obj, &js_args).map_err(js_err)
}

fn to_u8_array(data: &[u8]) -> JsValue {
    Uint8Array::from(data).into()
}

fn from_u8_array(v: JsValue) -> Result<Vec<u8>> {
    let arr = v
        .dyn_into::<Uint8Array>()
        .map_err(|_| Error::Wasm("expected Uint8Array from colorocket_wasm".to_owned()))?;
    Ok(arr.to_vec())
}

/// Root handle to an initialized `colorocket_wasm.wasm` JS module.
#[derive(Clone)]
pub struct Colorocket {
    module: JsValue,
}

impl Colorocket {
    /// Attach to the global `colorocket_wasm` JS module (`globalThis.colorocketWasm`
    /// or `globalThis.__colorocket_wasm`).
    pub fn open(_config: Config) -> Result<Self> {
        let global = js_sys::global();
        for key in ["colorocketWasm", "__colorocket_wasm", "colorocket"] {
            if let Ok(val) = Reflect::get(&global, &JsValue::from_str(key)) {
                if !val.is_undefined() && !val.is_null() {
                    return Self::from_wasm_module(val);
                }
            }
        }
        Err(Error::Wasm(
            "colorocket_wasm module not found on globalThis (expected globalThis.colorocketWasm)"
                .to_owned(),
        ))
    }

    /// Wrap an already-initialized `colorocket_wasm.wasm` wasm-bindgen JS module.
    pub fn from_wasm_module(module: JsValue) -> Result<Self> {
        if module.is_undefined() || module.is_null() {
            return Err(Error::InvalidArgument(
                "wasm module must be non-null".to_owned(),
            ));
        }
        Ok(Self { module })
    }

    /// Return the `colorocket_wasm` library version string.
    pub fn version(&self) -> String {
        call_js(&self.module, "version", &[])
            .ok()
            .and_then(|v| v.as_string())
            .unwrap_or_default()
    }

    pub fn color(&self) -> Color<'_> {
        Color {
            module: &self.module,
        }
    }

    pub fn image(&self) -> Image<'_> {
        Image {
            module: &self.module,
        }
    }

    pub fn halftone(&self) -> Halftone<'_> {
        Halftone {
            module: &self.module,
        }
    }

    pub fn codec(&self) -> Codec<'_> {
        Codec {
            module: &self.module,
        }
    }

    pub fn sublimation(&self) -> Sublimation<'_> {
        Sublimation {
            module: &self.module,
        }
    }

    pub fn thermal(&self) -> Thermal<'_> {
        Thermal {
            module: &self.module,
        }
    }
}

pub struct Color<'a> {
    module: &'a JsValue,
}

impl Color<'_> {
    #[allow(clippy::too_many_arguments)]
    pub fn icc_transform_rgba(
        &self,
        src_icc: Option<&[u8]>,
        dst_icc: &[u8],
        rgba_in: &[u8],
        width: u32,
        height: u32,
        intent: IccIntent,
        bpc: bool,
        _backend: IccBackend,
    ) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "iccTransformRgba",
            &[
                to_u8_array(src_icc.unwrap_or(&[])),
                to_u8_array(dst_icc),
                to_u8_array(rgba_in),
                JsValue::from(width),
                JsValue::from(height),
                JsValue::from(intent as i32),
                JsValue::from(bpc),
            ],
        )?;
        from_u8_array(res)
    }

    #[allow(clippy::too_many_arguments)]
    pub fn cmy_to_srgb_preview(
        &self,
        dst_icc: Option<&[u8]>,
        c: &[u8],
        m: &[u8],
        y: &[u8],
        width: u32,
        height: u32,
        _backend: IccBackend,
    ) -> Result<PreviewImage> {
        let res = call_js(
            self.module,
            "iccCmyToSrgbPreview",
            &[
                to_u8_array(dst_icc.unwrap_or(&[])),
                to_u8_array(c),
                to_u8_array(m),
                to_u8_array(y),
                JsValue::from(width),
                JsValue::from(height),
            ],
        )?;
        Ok(PreviewImage {
            rgb: from_u8_array(res)?,
            width,
            height,
            method: "wasm-moxcms".to_owned(),
        })
    }
}

pub struct Image<'a> {
    module: &'a JsValue,
}

#[derive(Serialize)]
struct CanvasReqJson {
    paper_width_mm: f64,
    paper_height_mm: f64,
    dpi_x: i32,
    dpi_y: i32,
    borderless: bool,
    nup: i32,
    src_width: Option<i32>,
    src_height: Option<i32>,
    round_page_dims: bool,
}

#[derive(Deserialize)]
struct CanvasRectJson {
    x: i32,
    y: i32,
    width: i32,
    height: i32,
}

#[derive(Deserialize)]
struct CanvasGeomJson {
    page_width_px: i32,
    page_height_px: i32,
    aligned_width_px: i32,
    canvas_width_px: i32,
    canvas_height_px: i32,
    nup_cols: i32,
    nup_rows: i32,
    nup_slots: i32,
    printable_rect: CanvasRectJson,
    slot_rects: Vec<CanvasRectJson>,
    rotate_source: bool,
}

impl Image<'_> {
    pub fn rgba_to_rgb_white(&self, rgba_in: &[u8], pixel_count: usize) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "rgbaToRgbWhite",
            &[to_u8_array(rgba_in), JsValue::from(pixel_count as u32)],
        )?;
        from_u8_array(res)
    }

    pub fn rgb_to_cmyk_planes(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<CmykPlanes> {
        let res = call_js(
            self.module,
            "rgbToCmykPlanes",
            &[to_u8_array(rgb_in), JsValue::from(width), JsValue::from(height)],
        )?;
        let raw = from_u8_array(res)?;
        let n = (width as usize) * (height as usize);
        if raw.len() < n * 4 {
            return Err(Error::Wasm("unexpected CMYK output length".to_owned()));
        }
        Ok(CmykPlanes {
            c: raw[0..n].to_vec(),
            m: raw[n..2 * n].to_vec(),
            y: raw[2 * n..3 * n].to_vec(),
            k: raw[3 * n..4 * n].to_vec(),
            width,
            height,
        })
    }

    pub fn rgb_to_cmy_planes(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<CmyPlanes> {
        let res = call_js(
            self.module,
            "rgbToCmyPlanes",
            &[to_u8_array(rgb_in), JsValue::from(width), JsValue::from(height)],
        )?;
        let raw = from_u8_array(res)?;
        let n = (width as usize) * (height as usize);
        if raw.len() < n * 3 {
            return Err(Error::Wasm("unexpected CMY output length".to_owned()));
        }
        Ok(CmyPlanes {
            c: raw[0..n].to_vec(),
            m: raw[n..2 * n].to_vec(),
            y: raw[2 * n..3 * n].to_vec(),
            width,
            height,
        })
    }

    pub fn rgb_to_mono_darkness(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "rgbToMonoDarkness",
            &[to_u8_array(rgb_in), JsValue::from(width), JsValue::from(height)],
        )?;
        from_u8_array(res)
    }

    pub fn vertical_line_beautify(&self, rgba_in: &[u8], width: u32, height: u32) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "verticalLineBeautify",
            &[to_u8_array(rgba_in), JsValue::from(width), JsValue::from(height)],
        )?;
        from_u8_array(res)
    }

    pub fn compute_canvas_geometry(&self, req: &CanvasGeometryRequest) -> Result<CanvasGeometry> {
        let payload = CanvasReqJson {
            paper_width_mm: req.paper_width_mm,
            paper_height_mm: req.paper_height_mm,
            dpi_x: req.dpi_x,
            dpi_y: req.dpi_y,
            borderless: req.borderless,
            nup: req.nup,
            src_width: if req.src_width > 0 { Some(req.src_width) } else { None },
            src_height: if req.src_height > 0 { Some(req.src_height) } else { None },
            round_page_dims: req.round_page_dims,
        };
        let req_json = serde_json::to_string(&payload).map_err(|e| Error::Wasm(e.to_string()))?;
        let res = call_js(
            self.module,
            "computeCanvasGeometry",
            &[JsValue::from_str(&req_json)],
        )?;
        let out_str = res
            .as_string()
            .ok_or_else(|| Error::Wasm("expected JSON string from computeCanvasGeometry".to_owned()))?;
        let g: CanvasGeomJson =
            serde_json::from_str(&out_str).map_err(|e| Error::Wasm(e.to_string()))?;
        Ok(CanvasGeometry {
            page_width_px: g.page_width_px,
            page_height_px: g.page_height_px,
            aligned_width_px: g.aligned_width_px,
            canvas_width_px: g.canvas_width_px,
            canvas_height_px: g.canvas_height_px,
            nup_cols: g.nup_cols,
            nup_rows: g.nup_rows,
            nup_slots: g.nup_slots,
            printable_rect: CanvasRect {
                x: g.printable_rect.x,
                y: g.printable_rect.y,
                width: g.printable_rect.width,
                height: g.printable_rect.height,
            },
            slot_rects: g
                .slot_rects
                .into_iter()
                .map(|r| CanvasRect {
                    x: r.x,
                    y: r.y,
                    width: r.width,
                    height: r.height,
                })
                .collect(),
            rotate_source: g.rotate_source,
        })
    }
}

pub struct Halftone<'a> {
    module: &'a JsValue,
}

impl Halftone<'_> {
    pub fn dither(
        &self,
        algo: DitherAlgorithm,
        buf_in: &[u8],
        width: u32,
        height: u32,
        channels: u8,
        threshold: u8,
    ) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "dither",
            &[
                JsValue::from(algo as i32),
                to_u8_array(buf_in),
                JsValue::from(width),
                JsValue::from(height),
                JsValue::from(channels),
                JsValue::from(threshold),
            ],
        )?;
        from_u8_array(res)
    }

    #[allow(clippy::too_many_arguments)]
    pub fn dither_strip(
        &self,
        algo: DitherAlgorithm,
        buf_in: &[u8],
        width: u32,
        rows: u32,
        has_next_row: bool,
        channels: u8,
        threshold: u8,
        row_offset: u32,
        carry_err_row: Option<&mut [i32]>,
    ) -> Result<Vec<u8>> {
        let js_carry = match &carry_err_row {
            Some(slice) => Int32Array::from(&**slice),
            None => Int32Array::new_with_length(0),
        };
        let res = call_js(
            self.module,
            "ditherStrip",
            &[
                JsValue::from(algo as i32),
                to_u8_array(buf_in),
                JsValue::from(width),
                JsValue::from(rows),
                JsValue::from(has_next_row),
                JsValue::from(channels),
                JsValue::from(threshold),
                JsValue::from(row_offset),
                js_carry.clone().into(),
            ],
        )?;
        if let Some(slice) = carry_err_row {
            js_carry.copy_to(slice);
        }
        from_u8_array(res)
    }

    pub fn pack_bits_msb(
        &self,
        channel: &[u8],
        width: u32,
        rows: u32,
        threshold: u8,
    ) -> Result<PackedBitPlane> {
        let res = call_js(
            self.module,
            "packBitsMsb",
            &[
                to_u8_array(channel),
                JsValue::from(width),
                JsValue::from(rows),
                JsValue::from(threshold),
            ],
        )?;
        let packed_bits = from_u8_array(
            Reflect::get(&res, &JsValue::from_str("packed_bits")).map_err(js_err)?,
        )?;
        let get_u32 = |k: &str| -> Result<u32> {
            Reflect::get(&res, &JsValue::from_str(k))
                .map_err(js_err)?
                .as_f64()
                .map(|v| v as u32)
                .ok_or_else(|| Error::Wasm(format!("missing numeric field '{k}'")))
        };
        let plane = PackedBitPlane {
            packed_bits,
            aligned_width: get_u32("aligned_width")?,
            stride: get_u32("stride")?,
            rows: get_u32("rows")?,
            dot_count: get_u32("dot_count")?,
        };
        if let Ok(free_fn) = Reflect::get(&res, &JsValue::from_str("free")) {
            if let Ok(func) = free_fn.dyn_into::<Function>() {
                let _ = func.call0(&res);
            }
        }
        Ok(plane)
    }

    pub fn unpack_bits_msb(&self, plane: &PackedBitPlane, width: u32) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "unpackBitsMsb",
            &[
                to_u8_array(&plane.packed_bits),
                JsValue::from(plane.aligned_width),
                JsValue::from(plane.stride),
                JsValue::from(plane.rows),
                JsValue::from(width),
            ],
        )?;
        from_u8_array(res)
    }
}

pub struct Codec<'a> {
    module: &'a JsValue,
}

impl Codec<'_> {
    pub fn t82_encode_band(
        &self,
        packed_bits: &[u8],
        aligned_width: u32,
        rows: u32,
        options: T82Options,
    ) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "t82EncodeBand",
            &[
                to_u8_array(packed_bits),
                JsValue::from(aligned_width),
                JsValue::from(rows),
                JsValue::from(options.bits()),
            ],
        )?;
        from_u8_array(res)
    }

    pub fn t82_decode_band(
        &self,
        jbig_payload: &[u8],
        aligned_width: u32,
        rows: u32,
        options: T82Options,
    ) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "t82DecodeBand",
            &[
                to_u8_array(jbig_payload),
                JsValue::from(aligned_width),
                JsValue::from(rows),
                JsValue::from(options.bits()),
            ],
        )?;
        from_u8_array(res)
    }

    pub fn lzo1x_compress(&self, input: &[u8]) -> Result<Vec<u8>> {
        let res = call_js(self.module, "lzo1xCompress", &[to_u8_array(input)])?;
        from_u8_array(res)
    }

    pub fn lzo1x_decompress(&self, input: &[u8], expected_len: usize) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "lzo1xDecompress",
            &[to_u8_array(input), JsValue::from(expected_len as u32)],
        )?;
        from_u8_array(res)
    }
}

pub struct Sublimation<'a> {
    module: &'a JsValue,
}

impl Sublimation<'_> {
    pub fn encode_ymc(&self, rgba: &[u8], width: u32, height: u32) -> Result<YmcPlanes> {
        let res = call_js(
            self.module,
            "sublimationEncodeYmc",
            &[to_u8_array(rgba), JsValue::from(width), JsValue::from(height)],
        )?;
        let raw = from_u8_array(res)?;
        let n = (width as usize) * (height as usize);
        if raw.len() < n * 3 {
            return Err(Error::Wasm("unexpected YMC output length".to_owned()));
        }
        Ok(YmcPlanes {
            y: raw[0..n].to_vec(),
            m: raw[n..2 * n].to_vec(),
            c: raw[2 * n..3 * n].to_vec(),
            width,
            height,
        })
    }

    pub fn encode_k_plane(&self, gray: &[u8], width: u32, height: u32) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "sublimationEncodeKPlane",
            &[to_u8_array(gray), JsValue::from(width), JsValue::from(height)],
        )?;
        from_u8_array(res)
    }

    pub fn encode_o_plane(&self, spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "sublimationEncodeOPlane",
            &[
                JsValue::from(spec.print_side),
                JsValue::from(spec.width),
                JsValue::from(spec.height),
                JsValue::from(spec.ribbon_type),
                JsValue::from(spec.print_mode),
                JsValue::from(spec.half_offset),
            ],
        )?;
        from_u8_array(res)
    }

    pub fn encode_s_plane(&self, gray: &[u8], spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "sublimationEncodeSPlane",
            &[
                to_u8_array(gray),
                JsValue::from(spec.print_side),
                JsValue::from(spec.width),
                JsValue::from(spec.height),
                JsValue::from(spec.ribbon_type),
                JsValue::from(spec.print_mode),
                JsValue::from(spec.half_offset),
            ],
        )?;
        from_u8_array(res)
    }

    pub fn encode_w_plane(&self, gray: &[u8], spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let res = call_js(
            self.module,
            "sublimationEncodeWPlane",
            &[
                to_u8_array(gray),
                JsValue::from(spec.print_side),
                JsValue::from(spec.width),
                JsValue::from(spec.height),
                JsValue::from(spec.ribbon_type),
                JsValue::from(spec.print_mode),
                JsValue::from(spec.half_offset),
            ],
        )?;
        from_u8_array(res)
    }
}

pub struct Thermal<'a> {
    module: &'a JsValue,
}

#[derive(Serialize)]
struct ThermalOptionsJson {
    frame_width: Option<usize>,
    frame_height: Option<usize>,
    fit_enabled: Option<bool>,
    fit_basis: Option<i32>,
    rotate_landscape: Option<bool>,
    sharpen_enabled: Option<bool>,
    intent: Option<i32>,
    black_point_compensation: Option<bool>,
    no_precalc: Option<bool>,
    black_mode: Option<i32>,
    lut_enabled: Option<bool>,
}

impl Thermal<'_> {
    #[allow(clippy::too_many_arguments)]
    pub fn convert_rgba(
        &self,
        pixels: &[u8],
        width: u32,
        height: u32,
        stride: usize,
        format: PixelFormat,
        dst_icc: &[u8],
        options: &ThermalOptions,
    ) -> Result<Vec<u8>> {
        let opt = ThermalOptionsJson {
            frame_width: (options.frame_width > 0).then_some(options.frame_width as usize),
            frame_height: (options.frame_height > 0).then_some(options.frame_height as usize),
            fit_enabled: Some(options.fit_enabled),
            fit_basis: Some(options.fit_basis as i32),
            rotate_landscape: Some(options.rotate_landscape),
            sharpen_enabled: Some(options.sharpen_enabled),
            intent: Some(options.intent as i32),
            black_point_compensation: Some(options.black_point_compensation),
            no_precalc: Some(options.no_precalc),
            black_mode: Some(options.black_mode as i32),
            lut_enabled: Some(options.lut_enabled),
        };
        let opt_json = serde_json::to_string(&opt).map_err(|e| Error::Wasm(e.to_string()))?;
        let res = call_js(
            self.module,
            "thermalConvertRgba",
            &[
                to_u8_array(pixels),
                JsValue::from(width),
                JsValue::from(height),
                JsValue::from(stride as u32),
                JsValue::from(format as i32),
                to_u8_array(dst_icc),
                JsValue::from_str(&opt_json),
            ],
        )?;
        from_u8_array(res)
    }
}
