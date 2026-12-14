//! External Rust runtime-loader SDK for `libcolorful` v2.0.0.
//!
//! Dynamically loads prebuilt `libcolorful.so` / `libcolorful.dylib` / `colorful.dll`
//! at runtime via `libloading` and exposes a safe, idiomatic 6-namespace API:
//! - [`Colorful::color`] — ICC profile probing, RGBA transforms, and reverse CMY preview
//! - [`Colorful::image`] — channel splitting, white compositing, EXIF orientation, canvas geometry
//! - [`Colorful::halftone`] — 7 dithering algorithms, streaming strips, MSB bit packing/unpacking
//! - [`Colorful::codec`] — ITU-T T.82 (JBIG-1) and LZO1X compression/decompression
//! - [`Colorful::sublimation`] — Y/M/C/K/O/S/W dye-sublimation ribbon plane encoders
//! - [`Colorful::thermal`] — isolated `rgb2cmy` thermal conversion engine

mod codec;
mod color;
mod error;
mod ffi;
mod halftone;
mod image;
mod registry;
mod sublimation;
mod thermal;
mod types;

use std::ffi::{c_char, CStr};
use std::path::PathBuf;
use std::sync::Arc;

pub use crate::codec::Codec;
pub use crate::color::Color;
pub use crate::error::{Error, Result, StatusCode};
pub use crate::halftone::Halftone;
pub use crate::image::Image;
pub use crate::registry::{
    Registry, DEFAULT_NATIVE_VERSION, DEFAULT_REGISTRY, DEFAULT_VARIANT, DEFAULT_VERSION,
};
pub use crate::sublimation::Sublimation;
pub use crate::thermal::{Thermal, ThermalEngine};
pub use crate::types::{
    BlackMode, CanvasGeometry, CanvasGeometryRequest, CanvasRect, CmyPlanes, CmykPlanes, Config,
    DitherAlgorithm, FitBasis, IccBackend, IccIntent, PackedBitPlane, PixelFormat, PreviewImage,
    ProfileInfo, RgbImage, RibbonPlaneSpec, T82Options, ThermalChannelParams, ThermalMode,
    ThermalOptions, ThermalResult, YmcPlanes,
};

use crate::ffi::{c_char_array_to_string, RawLibrary};

/// Root handle to a dynamically loaded `libcolorful` shared library.
#[derive(Clone)]
pub struct Colorful {
    raw: Arc<RawLibrary>,
    library_path: PathBuf,
}

impl Colorful {
    /// Resolve (via local override or built-in [`Registry`]) and dynamically load `libcolorful`.
    pub fn open(config: Config) -> Result<Self> {
        let library_path = Registry::resolve_library_path(&config)?;
        let raw = Arc::new(RawLibrary::load(&library_path)?);
        Ok(Self { raw, library_path })
    }

    /// Return the resolved filesystem path of the loaded shared library.
    pub fn library_path(&self) -> &std::path::Path {
        &self.library_path
    }

    /// Return the `libcolorful` library version string (`colorful_version`).
    pub fn version(&self) -> String {
        let ptr = unsafe { (self.raw.version)() };
        if ptr.is_null() {
            return String::new();
        }
        unsafe { CStr::from_ptr(ptr) }
            .to_string_lossy()
            .into_owned()
    }

    /// Return the thread-local last error message (`colorful_last_error`).
    pub fn last_error(&self) -> String {
        self.raw.last_error_message()
    }

    /// Return the thread-local last error code (`colorful_last_error_code`).
    pub fn last_error_code(&self) -> Option<StatusCode> {
        StatusCode::from_raw(self.raw.last_error_code_raw())
    }

    /// Return the UTF-8 directory containing the loaded shared library (`colorful_module_dir`).
    pub fn module_dir(&self) -> Result<String> {
        let mut buf = [0 as c_char; 4096];
        let rc = unsafe { (self.raw.module_dir)(buf.as_mut_ptr(), buf.len() as i32) };
        self.raw.check(rc)?;
        Ok(c_char_array_to_string(&buf))
    }

    /// General ICC color management namespace (`colorful_icc_*`).
    pub fn color(&self) -> Color<'_> {
        Color { raw: &self.raw }
    }

    /// General print image processing, EXIF orientation, and canvas geometry namespace (`colorful_img_*`).
    pub fn image(&self) -> Image<'_> {
        Image { raw: &self.raw }
    }

    /// Halftoning, streaming strip dithering, and 1-bit MSB packing namespace (`colorful_halftone_*`).
    pub fn halftone(&self) -> Halftone<'_> {
        Halftone { raw: &self.raw }
    }

    /// Print stream compression codecs namespace (`colorful_codec_*`).
    pub fn codec(&self) -> Codec<'_> {
        Codec { raw: &self.raw }
    }

    /// Dye-sublimation ribbon plane encoding namespace (`colorful_sublim_*`).
    pub fn sublimation(&self) -> Sublimation<'_> {
        Sublimation { raw: &self.raw }
    }

    /// Proprietary thermal `rgb2cmy` pipeline namespace (`colorful_thermal_*`).
    pub fn thermal(&self) -> Thermal<'_> {
        Thermal { raw: &self.raw }
    }
}
