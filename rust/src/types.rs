use std::path::PathBuf;

/// Runtime ICC backend selector (`COLOROCKET_BACKEND_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum IccBackend {
    #[default]
    Default = 0,
    Moxcms = 1,
    Lcms2 = 2,
}

/// ICC rendering intents (`COLOROCKET_INTENT_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum IccIntent {
    #[default]
    Perceptual = 0,
    RelativeColorimetric = 1,
    Saturation = 2,
    AbsoluteColorimetric = 3,
}

/// Input pixel layout (`COLOROCKET_PIXEL_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum PixelFormat {
    #[default]
    Rgb8 = 0,
    Rgba8 = 1,
    Bgra8 = 2,
    Rgbx8 = 3,
}

impl PixelFormat {
    pub fn bytes_per_pixel(self) -> usize {
        match self {
            Self::Rgb8 => 3,
            Self::Rgba8 | Self::Bgra8 | Self::Rgbx8 => 4,
        }
    }
}

/// K-channel handling for CMYK destination profiles (`COLOROCKET_BLACK_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum BlackMode {
    #[default]
    Fold = 0,
    Drop = 1,
}

/// Geometry scaling basis axis (`COLOROCKET_FIT_BASIS_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum FitBasis {
    #[default]
    Height = 0,
    Width = 1,
}

/// Thermal history subtraction mode (`COLOROCKET_THERMAL_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum ThermalMode {
    #[default]
    Additive = 0,
    Relative = 1,
}

/// Halftoning / dithering algorithm (`COLOROCKET_DITHER_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(i32)]
pub enum DitherAlgorithm {
    #[default]
    Threshold = 0,
    FloydSteinberg = 1,
    VendorRgbLut = 2,
    VendorMonoSerpentine = 3,
    Bayer8x8Inkjet = 4,
    Bayer8x8Sublimation = 5,
    TextLineEnhance = 6,
}

/// ITU-T T.82 (JBIG-1) option bitflags (`COLOROCKET_T82_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct T82Options(pub u32);

impl T82Options {
    pub const NONE: Self = Self(0);
    pub const TPBON: Self = Self(8);
    pub const LRLTWO: Self = Self(64);
    pub const DEFAULT: Self = Self(72);

    pub const fn bits(self) -> u32 {
        self.0
    }
}

impl Default for T82Options {
    fn default() -> Self {
        Self::DEFAULT
    }
}

impl std::ops::BitOr for T82Options {
    type Output = Self;
    fn bitor(self, rhs: Self) -> Self::Output {
        Self(self.0 | rhs.0)
    }
}

/// Configuration for opening `Colorocket`.
#[derive(Debug, Clone, Default)]
pub struct Config {
    /// Library release version (default: crate version `"2.0.3"`).
    pub version: Option<String>,
    /// Prebuilt binary ICC variant: `"moxcms"` (default), `"lcms2"`, or `"dual"`.
    pub variant: Option<String>,
    /// Base URL for release downloads (overrides `COLOROCKET_REGISTRY` and default GitHub Releases).
    pub registry: Option<String>,
    /// Local cache directory (overrides `COLOROCKET_CACHE_DIR` and `~/.cache/colorocket`).
    pub cache_dir: Option<PathBuf>,
    /// Direct path to an existing `libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll`.
    pub lib_path: Option<PathBuf>,
    /// Directory containing the platform shared library.
    pub lib_dir: Option<PathBuf>,
}

/// Read-only metadata probed from an ICC profile header.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ProfileInfo {
    pub colorspace: String,
    pub device_class: String,
    pub pcs: String,
    pub description: String,
    pub channels: u32,
}

/// Reverse-transformed sRGB preview image along with the conversion method used
/// (e.g. `"icc-reverse"` or `"1-CMY"`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PreviewImage {
    pub rgb: Vec<u8>,
    pub width: u32,
    pub height: u32,
    pub method: String,
}

/// Tightly packed 24-bit RGB image.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RgbImage {
    pub data: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

/// Planar 8-bit CMYK separation result.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CmykPlanes {
    pub c: Vec<u8>,
    pub m: Vec<u8>,
    pub y: Vec<u8>,
    pub k: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

/// Planar 8-bit CMY separation result.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CmyPlanes {
    pub c: Vec<u8>,
    pub m: Vec<u8>,
    pub y: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

/// Column-major dye-sublimation Y/M/C planes.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct YmcPlanes {
    pub y: Vec<u8>,
    pub m: Vec<u8>,
    pub c: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

/// MSB-first 1-bit packed plane result.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PackedBitPlane {
    pub packed_bits: Vec<u8>,
    pub aligned_width: u32,
    pub stride: u32,
    pub rows: u32,
    pub dot_count: u32,
}

/// Request parameters for computing print canvas geometry.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct CanvasGeometryRequest {
    pub paper_width_mm: f64,
    pub paper_height_mm: f64,
    pub dpi_x: i32,
    pub dpi_y: i32,
    pub borderless: bool,
    pub nup: i32,
    /// Source width in pixels (`<= 0` means auto-derive from paper dimensions).
    pub src_width: i32,
    /// Source height in pixels (`<= 0` means auto-derive from paper dimensions).
    pub src_height: i32,
    pub round_page_dims: bool,
}

impl Default for CanvasGeometryRequest {
    fn default() -> Self {
        Self {
            paper_width_mm: 210.0,
            paper_height_mm: 297.0,
            dpi_x: 300,
            dpi_y: 300,
            borderless: false,
            nup: 1,
            src_width: 0,
            src_height: 0,
            round_page_dims: false,
        }
    }
}

/// Integer rectangle inside a raster canvas.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct CanvasRect {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
}

/// Computed N-up and borderless/bordered print canvas geometry.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CanvasGeometry {
    pub page_width_px: i32,
    pub page_height_px: i32,
    pub aligned_width_px: i32,
    pub canvas_width_px: i32,
    pub canvas_height_px: i32,
    pub nup_cols: i32,
    pub nup_rows: i32,
    pub nup_slots: i32,
    pub printable_rect: CanvasRect,
    pub slot_rects: Vec<CanvasRect>,
    pub rotate_source: bool,
}

/// Ribbon plane specification for dye-sublimation O/S/W plane encoders.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct RibbonPlaneSpec {
    pub print_side: i32,
    pub width: u32,
    pub height: u32,
    pub ribbon_type: i32,
    pub print_mode: i32,
    pub half_offset: i32,
}

/// Per-channel 7-tap thermal history compensation parameters.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ThermalChannelParams {
    pub enabled: bool,
    pub mode: ThermalMode,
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

impl Default for ThermalChannelParams {
    fn default() -> Self {
        Self {
            enabled: false,
            mode: ThermalMode::Additive,
            weight: 0.0,
            keep_ratio: 1.0,
            up3: 0.0,
            up2: 0.0,
            up2s: 0.0,
            up1: 0.0,
            up1s: 0.0,
            cur: 1.0,
            dn: 0.0,
        }
    }
}

/// Configuration options for the thermal `rgb2cmy` engine.
#[derive(Debug, Clone, PartialEq)]
pub struct ThermalOptions {
    pub frame_width: i32,
    pub frame_height: i32,
    pub fit_enabled: bool,
    pub fit_basis: FitBasis,
    pub rotate_landscape: bool,
    pub paper_rgb: [u8; 3],
    pub sharpen_enabled: bool,
    pub sharpen_radius: i32,
    pub sharpen_threshold: i32,
    pub sharpen_amount: f64,
    pub sharpen_sigma: f64,
    pub src_profile: Option<String>,
    pub dst_profile: Option<String>,
    pub intent: IccIntent,
    pub black_point_compensation: bool,
    pub no_precalc: bool,
    pub black_mode: BlackMode,
    pub black_weight: [f64; 3],
    pub lut_enabled: bool,
    pub channel_order: [i32; 3],
    pub lut_file: Option<String>,
    pub thermal: [ThermalChannelParams; 3],
}

/// Output of a thermal `rgb2cmy` conversion run.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ThermalResult {
    /// Three contiguous planar channels (`3 * width * height` bytes) in the engine's `channel_order`.
    pub planes: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

impl ThermalResult {
    /// Slice view of plane `index` (`0`, `1`, or `2`).
    pub fn plane(&self, index: usize) -> Option<&[u8]> {
        if index >= 3 {
            return None;
        }
        let plane_len = (self.width as usize).checked_mul(self.height as usize)?;
        let start = index.checked_mul(plane_len)?;
        let end = start.checked_add(plane_len)?;
        self.planes.get(start..end)
    }
}
