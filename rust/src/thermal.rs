use std::ffi::{c_char, c_void, CStr, CString};
use std::sync::Arc;

use crate::error::{Error, Result, StatusCode};
use crate::ffi::{
    c_char_array_to_string, ColorocketThermal, ColorocketThermalEngine, ColorocketThermalOptions,
    RawLibrary, COLOROCKET_ABI_VERSION, COLOROCKET_E_BUFFER, COLOROCKET_OK,
};
use crate::types::{
    BlackMode, FitBasis, IccBackend, IccIntent, PixelFormat, PreviewImage, ThermalChannelParams,
    ThermalMode, ThermalOptions, ThermalResult,
};

/// Proprietary thermal `rgb2cmy` pipeline namespace (`colorocket_thermal_*`).
pub struct Thermal<'a> {
    pub(crate) raw: &'a Arc<RawLibrary>,
}

impl<'a> Thermal<'a> {
    /// Return default `ThermalOptions` initialized by `colorocket_thermal_options_init`.
    pub fn default_options(&self) -> ThermalOptions {
        let mut raw_opt = ColorocketThermalOptions::default();
        unsafe { (self.raw.thermal_options_init)(&mut raw_opt) };
        from_raw_options(&raw_opt)
    }

    /// Return default `ThermalOptions` initialized by `colorocket_thermal_options_init_ex`.
    pub fn default_options_ex(&self) -> ThermalOptions {
        let mut raw_opt = ColorocketThermalOptions::default();
        unsafe {
            (self.raw.thermal_options_init_ex)(
                &mut raw_opt,
                std::mem::size_of::<ColorocketThermalOptions>(),
            )
        };
        from_raw_options(&raw_opt)
    }

    /// Create a thermal conversion engine from `opt` (`colorocket_thermal_create`).
    pub fn create_engine(&self, opt: &ThermalOptions) -> Result<ThermalEngine> {
        let guard = CThermalOptions::from_options(opt)?;
        let ptr = unsafe { (self.raw.thermal_create)(&guard.raw) };
        if ptr.is_null() {
            let raw_code = self.raw.last_error_code_raw();
            let message = self.raw.last_error_message();
            return Err(Error::Abi {
                code: StatusCode::from_raw(raw_code),
                raw_code,
                message,
            });
        }
        Ok(ThermalEngine {
            raw: Arc::clone(self.raw),
            ptr,
        })
    }

    /// Create a thermal conversion engine with optional in-memory source/destination ICC profiles
    /// (`colorocket_thermal_create_ex`).
    pub fn create_engine_ex(
        &self,
        opt: &ThermalOptions,
        src_icc: Option<&[u8]>,
        dst_icc: Option<&[u8]>,
    ) -> Result<ThermalEngine> {
        let guard = CThermalOptions::from_options(opt)?;
        let (src_ptr, src_len) = opt_slice_ptr(src_icc);
        let (dst_ptr, dst_len) = opt_slice_ptr(dst_icc);
        let mut engine_ptr: *mut ColorocketThermalEngine = std::ptr::null_mut();
        let rc = unsafe {
            (self.raw.thermal_create_ex)(
                &guard.raw,
                src_ptr,
                src_len,
                dst_ptr,
                dst_len,
                &mut engine_ptr,
            )
        };
        self.raw.check(rc)?;
        if engine_ptr.is_null() {
            return Err(Error::Abi {
                code: Some(StatusCode::Run),
                raw_code: StatusCode::Run as i32,
                message: "colorocket_thermal_create_ex returned null engine".to_owned(),
            });
        }
        Ok(ThermalEngine {
            raw: Arc::clone(self.raw),
            ptr: engine_ptr,
        })
    }

    /// Create a thermal conversion engine with explicit runtime ICC backend selection
    /// (`colorocket_thermal_create_with_backend`).
    pub fn create_engine_with_backend(
        &self,
        opt: &ThermalOptions,
        src_icc: Option<&[u8]>,
        dst_icc: Option<&[u8]>,
        backend: IccBackend,
    ) -> Result<ThermalEngine> {
        let guard = CThermalOptions::from_options(opt)?;
        let (src_ptr, src_len) = opt_slice_ptr(src_icc);
        let (dst_ptr, dst_len) = opt_slice_ptr(dst_icc);
        let mut engine_ptr: *mut ColorocketThermalEngine = std::ptr::null_mut();
        let rc = unsafe {
            (self.raw.thermal_create_with_backend)(
                &guard.raw,
                src_ptr,
                src_len,
                dst_ptr,
                dst_len,
                backend as i32,
                &mut engine_ptr,
            )
        };
        self.raw.check(rc)?;
        if engine_ptr.is_null() {
            return Err(Error::Abi {
                code: Some(StatusCode::Run),
                raw_code: StatusCode::Run as i32,
                message: "colorocket_thermal_create_with_backend returned null engine".to_owned(),
            });
        }
        Ok(ThermalEngine {
            raw: Arc::clone(self.raw),
            ptr: engine_ptr,
        })
    }

    /// One-shot thermal conversion (`colorocket_thermal_convert`).
    pub fn convert(
        &self,
        opt: &ThermalOptions,
        rgb: &[u8],
        width: u32,
        height: u32,
    ) -> Result<ThermalResult> {
        let expected_in = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        if rgb.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgb too small: expected at least {expected_in} bytes, got {}",
                rgb.len()
            )));
        }
        let guard = CThermalOptions::from_options(opt)?;

        let frame_pixels = if opt.fit_enabled && opt.frame_width > 0 && opt.frame_height > 0 {
            (opt.frame_width as usize).saturating_mul(opt.frame_height as usize)
        } else {
            0
        };
        let initial_pixels = ((width as usize) * (height as usize)).max(frame_pixels);
        let mut out = vec![0u8; initial_pixels.saturating_mul(3)];
        let mut out_w: i32 = 0;
        let mut out_h: i32 = 0;

        let mut rc = unsafe {
            (self.raw.thermal_convert)(
                &guard.raw,
                rgb.as_ptr(),
                width as i32,
                height as i32,
                out.as_mut_ptr(),
                out.len(),
                &mut out_w,
                &mut out_h,
            )
        };
        if rc == COLOROCKET_E_BUFFER && out_w > 0 && out_h > 0 {
            let needed = (out_w as usize)
                .checked_mul(out_h as usize)
                .and_then(|n| n.checked_mul(3))
                .ok_or_else(|| Error::InvalidArgument("thermal output size overflow".to_owned()))?;
            out.resize(needed, 0);
            rc = unsafe {
                (self.raw.thermal_convert)(
                    &guard.raw,
                    rgb.as_ptr(),
                    width as i32,
                    height as i32,
                    out.as_mut_ptr(),
                    out.len(),
                    &mut out_w,
                    &mut out_h,
                )
            };
        }
        self.raw.check(rc)?;
        let actual_len = (out_w as usize) * (out_h as usize) * 3;
        out.truncate(actual_len);
        Ok(ThermalResult {
            planes: out,
            width: out_w as u32,
            height: out_h as u32,
        })
    }
}

/// Owned RAII handle to a thermal `rgb2cmy` conversion engine.
pub struct ThermalEngine {
    raw: Arc<RawLibrary>,
    ptr: *mut ColorocketThermalEngine,
}

// SAFETY: The opaque engine handle does not bind to a specific OS thread; mutable methods
// (`run`, `run_ex`) require `&mut self`, preventing concurrent mutable access.
unsafe impl Send for ThermalEngine {}

impl Drop for ThermalEngine {
    fn drop(&mut self) {
        if !self.ptr.is_null() {
            unsafe { (self.raw.thermal_destroy)(self.ptr) };
            self.ptr = std::ptr::null_mut();
        }
    }
}

impl ThermalEngine {
    /// Return a human-readable UTF-8 summary of the thermal engine configuration.
    pub fn describe(&self) -> String {
        let ptr = unsafe { (self.raw.thermal_describe)(self.ptr) };
        if ptr.is_null() {
            return String::new();
        }
        unsafe { CStr::from_ptr(ptr) }
            .to_string_lossy()
            .into_owned()
    }

    /// Return thread-local notes produced by the most recent run on this engine on this thread.
    pub fn notes(&self) -> String {
        let ptr = unsafe { (self.raw.thermal_notes)(self.ptr) };
        if ptr.is_null() {
            return String::new();
        }
        unsafe { CStr::from_ptr(ptr) }
            .to_string_lossy()
            .into_owned()
    }

    /// Query output dimensions `(out_w, out_h)` for an input image of size `in_w x in_h`.
    pub fn out_size(&self, in_w: u32, in_h: u32) -> Result<(u32, u32)> {
        let mut out_w: i32 = 0;
        let mut out_h: i32 = 0;
        let rc = unsafe {
            (self.raw.thermal_out_size)(
                self.ptr,
                in_w as i32,
                in_h as i32,
                &mut out_w,
                &mut out_h,
            )
        };
        self.raw.check(rc)?;
        Ok((out_w as u32, out_h as u32))
    }

    /// Convert a tightly packed RGB8 image into three planar CMY/YMC buffers.
    pub fn run(&mut self, rgb: &[u8], width: u32, height: u32) -> Result<ThermalResult> {
        let expected_in = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        if rgb.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgb too small: expected at least {expected_in} bytes, got {}",
                rgb.len()
            )));
        }
        let (est_w, est_h) = self.out_size(width, height)?;
        let out_len = (est_w as usize)
            .checked_mul(est_h as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("thermal output size overflow".to_owned()))?;
        let mut out = vec![0u8; out_len];
        let mut out_w: i32 = 0;
        let mut out_h: i32 = 0;
        let rc = unsafe {
            (self.raw.thermal_run)(
                self.ptr,
                rgb.as_ptr(),
                width as i32,
                height as i32,
                out.as_mut_ptr(),
                out.len(),
                &mut out_w,
                &mut out_h,
            )
        };
        self.raw.check(rc)?;
        Ok(ThermalResult {
            planes: out,
            width: out_w as u32,
            height: out_h as u32,
        })
    }

    /// Convert an image with explicit row stride (`0` = tightly packed) and `PixelFormat`.
    pub fn run_ex(
        &mut self,
        pixels: &[u8],
        width: u32,
        height: u32,
        stride: usize,
        pixel_format: PixelFormat,
    ) -> Result<ThermalResult> {
        let min_stride = (width as usize)
            .checked_mul(pixel_format.bytes_per_pixel())
            .ok_or_else(|| Error::InvalidArgument("stride overflow".to_owned()))?;
        let effective_stride = if stride == 0 { min_stride } else { stride };
        let expected_in = effective_stride
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("pixel buffer size overflow".to_owned()))?;
        if pixels.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "pixels too small: expected at least {expected_in} bytes, got {}",
                pixels.len()
            )));
        }
        let (est_w, est_h) = self.out_size(width, height)?;
        let out_len = (est_w as usize)
            .checked_mul(est_h as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("thermal output size overflow".to_owned()))?;
        let mut out = vec![0u8; out_len];
        let mut out_w: i32 = 0;
        let mut out_h: i32 = 0;
        let rc = unsafe {
            (self.raw.thermal_run_ex)(
                self.ptr,
                pixels.as_ptr(),
                width as i32,
                height as i32,
                stride,
                pixel_format as i32,
                out.as_mut_ptr(),
                out.len(),
                &mut out_w,
                &mut out_h,
            )
        };
        self.raw.check(rc)?;
        Ok(ThermalResult {
            planes: out,
            width: out_w as u32,
            height: out_h as u32,
        })
    }

    /// Reverse-transform thermal engine output planes (in the engine's `channel_order`)
    /// back into interleaved sRGB RGB8 for visual preview.
    pub fn preview(&self, planes: &[u8], width: u32, height: u32) -> Result<PreviewImage> {
        let len = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("preview dimensions overflow".to_owned()))?;
        if planes.len() < len {
            return Err(Error::InvalidArgument(format!(
                "planes too small: expected at least {len} bytes, got {}",
                planes.len()
            )));
        }
        let mut rgb = vec![0u8; len];
        let mut method_buf = [0 as c_char; 64];
        let rc = unsafe {
            (self.raw.thermal_preview)(
                self.ptr,
                planes.as_ptr(),
                width as i32,
                height as i32,
                rgb.as_mut_ptr(),
                rgb.len(),
                method_buf.as_mut_ptr(),
                method_buf.len(),
            )
        };
        if rc != COLOROCKET_OK {
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(PreviewImage {
            rgb,
            width,
            height,
            method: c_char_array_to_string(&method_buf),
        })
    }
}

struct CThermalOptions {
    raw: ColorocketThermalOptions,
    _src_profile: Option<CString>,
    _dst_profile: Option<CString>,
    _lut_file: Option<CString>,
}

impl CThermalOptions {
    fn from_options(opt: &ThermalOptions) -> Result<Self> {
        let src_profile = opt
            .src_profile
            .as_deref()
            .map(|s| {
                CString::new(s).map_err(|_| {
                    Error::InvalidArgument("src_profile contains interior NUL byte".to_owned())
                })
            })
            .transpose()?;
        let dst_profile = opt
            .dst_profile
            .as_deref()
            .map(|s| {
                CString::new(s).map_err(|_| {
                    Error::InvalidArgument("dst_profile contains interior NUL byte".to_owned())
                })
            })
            .transpose()?;
        let lut_file = opt
            .lut_file
            .as_deref()
            .map(|s| {
                CString::new(s).map_err(|_| {
                    Error::InvalidArgument("lut_file contains interior NUL byte".to_owned())
                })
            })
            .transpose()?;

        let raw = ColorocketThermalOptions {
            struct_size: std::mem::size_of::<ColorocketThermalOptions>() as u32,
            abi_version: COLOROCKET_ABI_VERSION,
            frame_width: opt.frame_width,
            frame_height: opt.frame_height,
            fit_enabled: i32::from(opt.fit_enabled),
            fit_basis: opt.fit_basis as i32,
            rotate_landscape: i32::from(opt.rotate_landscape),
            paper_rgb: opt.paper_rgb,
            _reserved0: 0,
            sharpen_enabled: i32::from(opt.sharpen_enabled),
            sharpen_radius: opt.sharpen_radius,
            sharpen_threshold: opt.sharpen_threshold,
            sharpen_amount: opt.sharpen_amount,
            sharpen_sigma: opt.sharpen_sigma,
            src_profile: src_profile
                .as_ref()
                .map_or(std::ptr::null(), |c| c.as_ptr()),
            dst_profile: dst_profile
                .as_ref()
                .map_or(std::ptr::null(), |c| c.as_ptr()),
            intent: opt.intent as i32,
            black_point_compensation: i32::from(opt.black_point_compensation),
            no_precalc: i32::from(opt.no_precalc),
            black_mode: opt.black_mode as i32,
            black_weight: opt.black_weight,
            lut_enabled: i32::from(opt.lut_enabled),
            channel_order: opt.channel_order,
            lut_file: lut_file.as_ref().map_or(std::ptr::null(), |c| c.as_ptr()),
            thermal: opt.thermal.map(to_raw_thermal),
        };

        Ok(Self {
            raw,
            _src_profile: src_profile,
            _dst_profile: dst_profile,
            _lut_file: lut_file,
        })
    }
}

fn to_raw_thermal(t: ThermalChannelParams) -> ColorocketThermal {
    ColorocketThermal {
        enabled: i32::from(t.enabled),
        mode: t.mode as i32,
        weight: t.weight,
        keep_ratio: t.keep_ratio,
        up3: t.up3,
        up2: t.up2,
        up2s: t.up2s,
        up1: t.up1,
        up1s: t.up1s,
        cur: t.cur,
        dn: t.dn,
    }
}

fn from_raw_thermal(t: ColorocketThermal) -> ThermalChannelParams {
    ThermalChannelParams {
        enabled: t.enabled != 0,
        mode: match t.mode {
            1 => ThermalMode::Relative,
            _ => ThermalMode::Additive,
        },
        weight: t.weight,
        keep_ratio: t.keep_ratio,
        up3: t.up3,
        up2: t.up2,
        up2s: t.up2s,
        up1: t.up1,
        up1s: t.up1s,
        cur: t.cur,
        dn: t.dn,
    }
}

fn from_raw_options(raw: &ColorocketThermalOptions) -> ThermalOptions {
    let read_opt_cstr = |ptr: *const c_char| -> Option<String> {
        if ptr.is_null() {
            None
        } else {
            Some(unsafe { CStr::from_ptr(ptr) }.to_string_lossy().into_owned())
        }
    };
    ThermalOptions {
        frame_width: raw.frame_width,
        frame_height: raw.frame_height,
        fit_enabled: raw.fit_enabled != 0,
        fit_basis: match raw.fit_basis {
            1 => FitBasis::Width,
            _ => FitBasis::Height,
        },
        rotate_landscape: raw.rotate_landscape != 0,
        paper_rgb: raw.paper_rgb,
        sharpen_enabled: raw.sharpen_enabled != 0,
        sharpen_radius: raw.sharpen_radius,
        sharpen_threshold: raw.sharpen_threshold,
        sharpen_amount: raw.sharpen_amount,
        sharpen_sigma: raw.sharpen_sigma,
        src_profile: read_opt_cstr(raw.src_profile),
        dst_profile: read_opt_cstr(raw.dst_profile),
        intent: match raw.intent {
            1 => IccIntent::RelativeColorimetric,
            2 => IccIntent::Saturation,
            3 => IccIntent::AbsoluteColorimetric,
            _ => IccIntent::Perceptual,
        },
        black_point_compensation: raw.black_point_compensation != 0,
        no_precalc: raw.no_precalc != 0,
        black_mode: match raw.black_mode {
            1 => BlackMode::Drop,
            _ => BlackMode::Fold,
        },
        black_weight: raw.black_weight,
        lut_enabled: raw.lut_enabled != 0,
        channel_order: raw.channel_order,
        lut_file: read_opt_cstr(raw.lut_file),
        thermal: raw.thermal.map(from_raw_thermal),
    }
}

fn opt_slice_ptr(slice: Option<&[u8]>) -> (*const c_void, usize) {
    match slice {
        Some(s) if !s.is_empty() => (s.as_ptr() as *const c_void, s.len()),
        _ => (std::ptr::null(), 0),
    }
}
