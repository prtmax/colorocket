use std::ffi::{c_char, c_void, CStr};
use std::path::Path;

use libloading::Library;

use crate::error::{Error, Result, StatusCode};

pub const COLOROCKET_ABI_VERSION: u32 = 2;
pub const COLOROCKET_OK: i32 = 0;
pub const COLOROCKET_E_BUFFER: i32 = 2;
pub const COLOROCKET_MAX_NUP_SLOTS: usize = 64;

#[repr(C)]
pub struct ColorocketThermalEngine {
    _private: [u8; 0],
}

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct ColorocketBuffer {
    pub data: *mut u8,
    pub len: usize,
}

impl Default for ColorocketBuffer {
    fn default() -> Self {
        Self {
            data: std::ptr::null_mut(),
            len: 0,
        }
    }
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct ColorocketPackedBitPlane {
    pub packed_bits: ColorocketBuffer,
    pub aligned_width: u32,
    pub stride: u32,
    pub rows: u32,
    pub dot_count: u32,
}

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct ColorocketProfileInfo {
    pub colorspace: [c_char; 16],
    pub device_class: [c_char; 16],
    pub pcs: [c_char; 16],
    pub description: [c_char; 256],
    pub channels: u32,
}

impl Default for ColorocketProfileInfo {
    fn default() -> Self {
        Self {
            colorspace: [0; 16],
            device_class: [0; 16],
            pcs: [0; 16],
            description: [0; 256],
            channels: 0,
        }
    }
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct ColorocketCanvasGeometryRequest {
    pub paper_width_mm: f64,
    pub paper_height_mm: f64,
    pub dpi_x: i32,
    pub dpi_y: i32,
    pub borderless: i32,
    pub nup: i32,
    pub src_width: i32,
    pub src_height: i32,
    pub round_page_dims: i32,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct ColorocketCanvasRect {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
}

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct ColorocketCanvasGeometry {
    pub page_width_px: i32,
    pub page_height_px: i32,
    pub aligned_width_px: i32,
    pub canvas_width_px: i32,
    pub canvas_height_px: i32,
    pub nup_cols: i32,
    pub nup_rows: i32,
    pub nup_slots: i32,
    pub printable_rect: ColorocketCanvasRect,
    pub slot_count: u32,
    pub slot_rects: [ColorocketCanvasRect; COLOROCKET_MAX_NUP_SLOTS],
    pub rotate_source: i32,
}

impl Default for ColorocketCanvasGeometry {
    fn default() -> Self {
        Self {
            page_width_px: 0,
            page_height_px: 0,
            aligned_width_px: 0,
            canvas_width_px: 0,
            canvas_height_px: 0,
            nup_cols: 0,
            nup_rows: 0,
            nup_slots: 0,
            printable_rect: ColorocketCanvasRect::default(),
            slot_count: 0,
            slot_rects: [ColorocketCanvasRect::default(); COLOROCKET_MAX_NUP_SLOTS],
            rotate_source: 0,
        }
    }
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct ColorocketRibbonPlaneSpec {
    pub print_side: i32,
    pub width: u32,
    pub height: u32,
    pub ribbon_type: i32,
    pub print_mode: i32,
    pub half_offset: i32,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct ColorocketThermal {
    pub enabled: i32,
    pub mode: i32,
    pub weight: f64,
    pub keep_ratio: f64,
    pub up3: f64,
    pub up2: f64,
    pub up2s: f64,
    pub up1: f64,
    pub up1s: f64,
    pub cur: f64,
    pub dn: f64,
}

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct ColorocketThermalOptions {
    pub struct_size: u32,
    pub abi_version: u32,
    pub frame_width: i32,
    pub frame_height: i32,
    pub fit_enabled: i32,
    pub fit_basis: i32,
    pub rotate_landscape: i32,
    pub paper_rgb: [u8; 3],
    pub _reserved0: u8,
    pub sharpen_enabled: i32,
    pub sharpen_radius: i32,
    pub sharpen_threshold: i32,
    pub sharpen_amount: f64,
    pub sharpen_sigma: f64,
    pub src_profile: *const c_char,
    pub dst_profile: *const c_char,
    pub intent: i32,
    pub black_point_compensation: i32,
    pub no_precalc: i32,
    pub black_mode: i32,
    pub black_weight: [f64; 3],
    pub lut_enabled: i32,
    pub channel_order: [i32; 3],
    pub lut_file: *const c_char,
    pub thermal: [ColorocketThermal; 3],
}

impl Default for ColorocketThermalOptions {
    fn default() -> Self {
        Self {
            struct_size: std::mem::size_of::<Self>() as u32,
            abi_version: COLOROCKET_ABI_VERSION,
            frame_width: 0,
            frame_height: 0,
            fit_enabled: 0,
            fit_basis: 0,
            rotate_landscape: 0,
            paper_rgb: [255, 255, 255],
            _reserved0: 0,
            sharpen_enabled: 0,
            sharpen_radius: 0,
            sharpen_threshold: 0,
            sharpen_amount: 0.0,
            sharpen_sigma: 0.0,
            src_profile: std::ptr::null(),
            dst_profile: std::ptr::null(),
            intent: 0,
            black_point_compensation: 0,
            no_precalc: 0,
            black_mode: 0,
            black_weight: [0.0; 3],
            lut_enabled: 0,
            channel_order: [0, 1, 2],
            lut_file: std::ptr::null(),
            thermal: [ColorocketThermal::default(); 3],
        }
    }
}

// All 42 C ABI function pointer types from `colorocket.h`.
pub type FnVersion = unsafe extern "C" fn() -> *const c_char;
pub type FnLastError = unsafe extern "C" fn() -> *const c_char;
pub type FnLastErrorCode = unsafe extern "C" fn() -> i32;
pub type FnModuleDir = unsafe extern "C" fn(*mut c_char, i32) -> i32;
pub type FnBufferFree = unsafe extern "C" fn(*mut ColorocketBuffer);

pub type FnIccProbe =
    unsafe extern "C" fn(*const u8, usize, i32, *mut ColorocketProfileInfo) -> i32;
pub type FnIccTransformRgba = unsafe extern "C" fn(
    *const u8,
    usize,
    *const u8,
    usize,
    *const u8,
    u32,
    u32,
    i32,
    i32,
    i32,
    *mut u8,
    usize,
) -> i32;
pub type FnIccCmyToSrgbPreview = unsafe extern "C" fn(
    *const u8,
    usize,
    *const u8,
    *const u8,
    *const u8,
    u32,
    u32,
    i32,
    *mut u8,
    usize,
    *mut c_char,
    usize,
) -> i32;

pub type FnImgRgbaToRgbWhite = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
pub type FnImgRgbToCmykPlanes = unsafe extern "C" fn(
    *const u8,
    u32,
    u32,
    *mut u8,
    *mut u8,
    *mut u8,
    *mut u8,
    usize,
) -> i32;
pub type FnImgRgbToCmyPlanes =
    unsafe extern "C" fn(*const u8, u32, u32, *mut u8, *mut u8, *mut u8, usize) -> i32;
pub type FnImgRgbToMonoDarkness =
    unsafe extern "C" fn(*const u8, u32, u32, *mut u8, usize) -> i32;
pub type FnImgVerticalLineBeautify =
    unsafe extern "C" fn(*const u8, u32, u32, *mut u8, usize) -> i32;
pub type FnImgCanvasGeometry =
    unsafe extern "C" fn(*const ColorocketCanvasGeometryRequest, *mut ColorocketCanvasGeometry) -> i32;
pub type FnImgExifOrientation = unsafe extern "C" fn(*const c_void, usize, *mut i32) -> i32;
pub type FnImgApplyOrientation = unsafe extern "C" fn(
    *const u8,
    i32,
    i32,
    i32,
    *mut u8,
    usize,
    *mut i32,
    *mut i32,
) -> i32;

pub type FnHalftoneDither =
    unsafe extern "C" fn(i32, *const u8, u32, u32, u8, u8, *mut u8, usize) -> i32;
pub type FnHalftoneDitherStrip = unsafe extern "C" fn(
    i32,
    *const u8,
    u32,
    u32,
    i32,
    u8,
    u8,
    u32,
    *mut i32,
    usize,
    *mut u8,
    usize,
) -> i32;
pub type FnHalftonePackBitsMsb =
    unsafe extern "C" fn(*const u8, u32, u32, u8, *mut ColorocketPackedBitPlane) -> i32;
pub type FnHalftoneUnpackBitsMsb =
    unsafe extern "C" fn(*const ColorocketPackedBitPlane, u32, *mut u8, usize) -> i32;

pub type FnCodecT82EncodeBand =
    unsafe extern "C" fn(*const u8, usize, u32, u32, u32, *mut ColorocketBuffer) -> i32;
pub type FnCodecT82DecodeBand =
    unsafe extern "C" fn(*const u8, usize, u32, u32, u32, *mut u8, usize) -> i32;
pub type FnCodecLzo1xCompress =
    unsafe extern "C" fn(*const u8, usize, *mut ColorocketBuffer) -> i32;
pub type FnCodecLzo1xDecompress =
    unsafe extern "C" fn(*const u8, usize, usize, *mut u8, usize) -> i32;

pub type FnSublimEncodeYmc =
    unsafe extern "C" fn(*const u8, u32, u32, *mut u8, *mut u8, *mut u8, usize) -> i32;
pub type FnSublimEncodeKPlane =
    unsafe extern "C" fn(*const u8, u32, u32, *mut ColorocketBuffer) -> i32;
pub type FnSublimEncodeOPlane =
    unsafe extern "C" fn(*const ColorocketRibbonPlaneSpec, *mut ColorocketBuffer) -> i32;
pub type FnSublimEncodeSPlane = unsafe extern "C" fn(
    *const u8,
    usize,
    *const ColorocketRibbonPlaneSpec,
    *mut ColorocketBuffer,
) -> i32;
pub type FnSublimEncodeWPlane = unsafe extern "C" fn(
    *const u8,
    usize,
    *const ColorocketRibbonPlaneSpec,
    *mut ColorocketBuffer,
) -> i32;

pub type FnThermalOptionsInitEx = unsafe extern "C" fn(*mut ColorocketThermalOptions, usize);
pub type FnThermalOptionsInit = unsafe extern "C" fn(*mut ColorocketThermalOptions);
pub type FnThermalCreate =
    unsafe extern "C" fn(*const ColorocketThermalOptions) -> *mut ColorocketThermalEngine;
pub type FnThermalCreateEx = unsafe extern "C" fn(
    *const ColorocketThermalOptions,
    *const c_void,
    usize,
    *const c_void,
    usize,
    *mut *mut ColorocketThermalEngine,
) -> i32;
pub type FnThermalCreateWithBackend = unsafe extern "C" fn(
    *const ColorocketThermalOptions,
    *const c_void,
    usize,
    *const c_void,
    usize,
    i32,
    *mut *mut ColorocketThermalEngine,
) -> i32;
pub type FnThermalDestroy = unsafe extern "C" fn(*mut ColorocketThermalEngine);
pub type FnThermalDescribe = unsafe extern "C" fn(*const ColorocketThermalEngine) -> *const c_char;
pub type FnThermalNotes = unsafe extern "C" fn(*const ColorocketThermalEngine) -> *const c_char;
pub type FnThermalOutSize =
    unsafe extern "C" fn(*const ColorocketThermalEngine, i32, i32, *mut i32, *mut i32) -> i32;
pub type FnThermalRun = unsafe extern "C" fn(
    *mut ColorocketThermalEngine,
    *const u8,
    i32,
    i32,
    *mut u8,
    usize,
    *mut i32,
    *mut i32,
) -> i32;
pub type FnThermalRunEx = unsafe extern "C" fn(
    *mut ColorocketThermalEngine,
    *const u8,
    i32,
    i32,
    usize,
    i32,
    *mut u8,
    usize,
    *mut i32,
    *mut i32,
) -> i32;
pub type FnThermalPreview = unsafe extern "C" fn(
    *const ColorocketThermalEngine,
    *const u8,
    i32,
    i32,
    *mut u8,
    usize,
    *mut c_char,
    usize,
) -> i32;
pub type FnThermalConvert = unsafe extern "C" fn(
    *const ColorocketThermalOptions,
    *const u8,
    i32,
    i32,
    *mut u8,
    usize,
    *mut i32,
    *mut i32,
) -> i32;

/// Dynamically loaded handle holding all 42 `libcolorocket` C ABI function pointers.
pub struct RawLibrary {
    // Function pointers resolved from `_lib`. `_lib` must stay alive as long as any
    // function pointer is used (Rust drops struct fields in declaration order, so
    // `_lib` is declared last).
    pub version: FnVersion,
    pub last_error: FnLastError,
    pub last_error_code: FnLastErrorCode,
    pub module_dir: FnModuleDir,
    pub buffer_free: FnBufferFree,

    pub icc_probe: FnIccProbe,
    pub icc_transform_rgba: FnIccTransformRgba,
    pub icc_cmy_to_srgb_preview: FnIccCmyToSrgbPreview,

    pub img_rgba_to_rgb_white: FnImgRgbaToRgbWhite,
    pub img_rgb_to_cmyk_planes: FnImgRgbToCmykPlanes,
    pub img_rgb_to_cmy_planes: FnImgRgbToCmyPlanes,
    pub img_rgb_to_mono_darkness: FnImgRgbToMonoDarkness,
    pub img_vertical_line_beautify: FnImgVerticalLineBeautify,
    pub img_canvas_geometry: FnImgCanvasGeometry,
    pub img_exif_orientation: FnImgExifOrientation,
    pub img_apply_orientation: FnImgApplyOrientation,

    pub halftone_dither: FnHalftoneDither,
    pub halftone_dither_strip: FnHalftoneDitherStrip,
    pub halftone_pack_bits_msb: FnHalftonePackBitsMsb,
    pub halftone_unpack_bits_msb: FnHalftoneUnpackBitsMsb,

    pub codec_t82_encode_band: FnCodecT82EncodeBand,
    pub codec_t82_decode_band: FnCodecT82DecodeBand,
    pub codec_lzo1x_compress: FnCodecLzo1xCompress,
    pub codec_lzo1x_decompress: FnCodecLzo1xDecompress,

    pub sublim_encode_ymc: FnSublimEncodeYmc,
    pub sublim_encode_k_plane: FnSublimEncodeKPlane,
    pub sublim_encode_o_plane: FnSublimEncodeOPlane,
    pub sublim_encode_s_plane: FnSublimEncodeSPlane,
    pub sublim_encode_w_plane: FnSublimEncodeWPlane,

    pub thermal_options_init_ex: FnThermalOptionsInitEx,
    pub thermal_options_init: FnThermalOptionsInit,
    pub thermal_create: FnThermalCreate,
    pub thermal_create_ex: FnThermalCreateEx,
    pub thermal_create_with_backend: FnThermalCreateWithBackend,
    pub thermal_destroy: FnThermalDestroy,
    pub thermal_describe: FnThermalDescribe,
    pub thermal_notes: FnThermalNotes,
    pub thermal_out_size: FnThermalOutSize,
    pub thermal_run: FnThermalRun,
    pub thermal_run_ex: FnThermalRunEx,
    pub thermal_preview: FnThermalPreview,
    pub thermal_convert: FnThermalConvert,

    _lib: Library,
}

unsafe fn load_sym<T: Copy>(lib: &Library, name: &'static str) -> Result<T> {
    let mut nul_name = Vec::with_capacity(name.len() + 1);
    nul_name.extend_from_slice(name.as_bytes());
    nul_name.push(0);
    let sym = lib
        .get::<T>(&nul_name)
        .map_err(|source| Error::SymbolLoad { symbol: name, source })?;
    Ok(*sym)
}

impl RawLibrary {
    pub fn load(path: &Path) -> Result<Self> {
        // SAFETY: Loading a dynamic library executes its platform initializers.
        // The caller supplies a verified or user-configured libcolorocket binary.
        let lib = unsafe { Library::new(path) }.map_err(|source| Error::LibraryLoad {
            path: path.display().to_string(),
            source,
        })?;

        unsafe {
            Ok(Self {
                version: load_sym(&lib, "colorocket_version")?,
                last_error: load_sym(&lib, "colorocket_last_error")?,
                last_error_code: load_sym(&lib, "colorocket_last_error_code")?,
                module_dir: load_sym(&lib, "colorocket_module_dir")?,
                buffer_free: load_sym(&lib, "colorocket_buffer_free")?,

                icc_probe: load_sym(&lib, "colorocket_icc_probe")?,
                icc_transform_rgba: load_sym(&lib, "colorocket_icc_transform_rgba")?,
                icc_cmy_to_srgb_preview: load_sym(&lib, "colorocket_icc_cmy_to_srgb_preview")?,

                img_rgba_to_rgb_white: load_sym(&lib, "colorocket_img_rgba_to_rgb_white")?,
                img_rgb_to_cmyk_planes: load_sym(&lib, "colorocket_img_rgb_to_cmyk_planes")?,
                img_rgb_to_cmy_planes: load_sym(&lib, "colorocket_img_rgb_to_cmy_planes")?,
                img_rgb_to_mono_darkness: load_sym(&lib, "colorocket_img_rgb_to_mono_darkness")?,
                img_vertical_line_beautify: load_sym(&lib, "colorocket_img_vertical_line_beautify")?,
                img_canvas_geometry: load_sym(&lib, "colorocket_img_canvas_geometry")?,
                img_exif_orientation: load_sym(&lib, "colorocket_img_exif_orientation")?,
                img_apply_orientation: load_sym(&lib, "colorocket_img_apply_orientation")?,

                halftone_dither: load_sym(&lib, "colorocket_halftone_dither")?,
                halftone_dither_strip: load_sym(&lib, "colorocket_halftone_dither_strip")?,
                halftone_pack_bits_msb: load_sym(&lib, "colorocket_halftone_pack_bits_msb")?,
                halftone_unpack_bits_msb: load_sym(&lib, "colorocket_halftone_unpack_bits_msb")?,

                codec_t82_encode_band: load_sym(&lib, "colorocket_codec_t82_encode_band")?,
                codec_t82_decode_band: load_sym(&lib, "colorocket_codec_t82_decode_band")?,
                codec_lzo1x_compress: load_sym(&lib, "colorocket_codec_lzo1x_compress")?,
                codec_lzo1x_decompress: load_sym(&lib, "colorocket_codec_lzo1x_decompress")?,

                sublim_encode_ymc: load_sym(&lib, "colorocket_sublim_encode_ymc")?,
                sublim_encode_k_plane: load_sym(&lib, "colorocket_sublim_encode_k_plane")?,
                sublim_encode_o_plane: load_sym(&lib, "colorocket_sublim_encode_o_plane")?,
                sublim_encode_s_plane: load_sym(&lib, "colorocket_sublim_encode_s_plane")?,
                sublim_encode_w_plane: load_sym(&lib, "colorocket_sublim_encode_w_plane")?,

                thermal_options_init_ex: load_sym(&lib, "colorocket_thermal_options_init_ex")?,
                thermal_options_init: load_sym(&lib, "colorocket_thermal_options_init")?,
                thermal_create: load_sym(&lib, "colorocket_thermal_create")?,
                thermal_create_ex: load_sym(&lib, "colorocket_thermal_create_ex")?,
                thermal_create_with_backend: load_sym(
                    &lib,
                    "colorocket_thermal_create_with_backend",
                )?,
                thermal_destroy: load_sym(&lib, "colorocket_thermal_destroy")?,
                thermal_describe: load_sym(&lib, "colorocket_thermal_describe")?,
                thermal_notes: load_sym(&lib, "colorocket_thermal_notes")?,
                thermal_out_size: load_sym(&lib, "colorocket_thermal_out_size")?,
                thermal_run: load_sym(&lib, "colorocket_thermal_run")?,
                thermal_run_ex: load_sym(&lib, "colorocket_thermal_run_ex")?,
                thermal_preview: load_sym(&lib, "colorocket_thermal_preview")?,
                thermal_convert: load_sym(&lib, "colorocket_thermal_convert")?,

                _lib: lib,
            })
        }
    }

    pub fn last_error_message(&self) -> String {
        let ptr = unsafe { (self.last_error)() };
        if ptr.is_null() {
            return String::new();
        }
        unsafe { CStr::from_ptr(ptr) }
            .to_string_lossy()
            .into_owned()
    }

    pub fn last_error_code_raw(&self) -> i32 {
        unsafe { (self.last_error_code)() }
    }

    pub fn check(&self, rc: i32) -> Result<()> {
        if rc == COLOROCKET_OK {
            return Ok(());
        }
        let message = self.last_error_message();
        Err(Error::Abi {
            code: StatusCode::from_raw(rc),
            raw_code: rc,
            message,
        })
    }

    /// Copies a library-owned `ColorocketBuffer` into a Rust `Vec<u8>` and frees it via
    /// `colorocket_buffer_free`.
    pub fn take_buffer(&self, mut buf: ColorocketBuffer) -> Vec<u8> {
        let out = if !buf.data.is_null() && buf.len > 0 {
            unsafe { std::slice::from_raw_parts(buf.data, buf.len) }.to_vec()
        } else {
            Vec::new()
        };
        unsafe { (self.buffer_free)(&mut buf) };
        out
    }
}

pub fn c_char_array_to_string(buf: &[c_char]) -> String {
    let bytes: Vec<u8> = buf
        .iter()
        .take_while(|&&c| c != 0)
        .map(|&c| c as u8)
        .collect();
    String::from_utf8_lossy(&bytes).into_owned()
}
