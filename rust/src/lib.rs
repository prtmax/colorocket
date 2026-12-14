//! External Rust SDK for `colorocket` v2.0.3.
//!
//! - **Native (`#[cfg(not(target_arch = "wasm32"))]`)**: dynamically loads prebuilt
//!   `libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll` at runtime via `libloading`
//!   with `COLOROCKET_REGISTRY` + `SHA256SUMS` caching.
//! - **Web/WASM (`#[cfg(target_arch = "wasm32")]`)**: bridges to `colorocket_wasm.wasm`
//!   via `wasm-bindgen` / `js-sys` for browser Rust frameworks (Leptos, Yew, Dioxus).
//!
//! Exposes a safe, idiomatic 6-namespace API:
//! - [`Colorocket::color`] — ICC profile probing, RGBA transforms, and reverse CMY preview
//! - [`Colorocket::image`] — channel splitting, white compositing, EXIF orientation, canvas geometry
//! - [`Colorocket::halftone`] — 7 dithering algorithms, streaming strips, MSB bit packing/unpacking
//! - [`Colorocket::codec`] — ITU-T T.82 (JBIG-1) and LZO1X compression/decompression
//! - [`Colorocket::sublimation`] — Y/M/C/K/O/S/W dye-sublimation ribbon plane encoders
//! - [`Colorocket::thermal`] — isolated `rgb2cmy` thermal conversion engine

mod error;
mod types;

#[cfg(not(target_arch = "wasm32"))]
mod codec;
#[cfg(not(target_arch = "wasm32"))]
mod color;
#[cfg(not(target_arch = "wasm32"))]
mod ffi;
#[cfg(not(target_arch = "wasm32"))]
mod halftone;
#[cfg(not(target_arch = "wasm32"))]
mod image;
#[cfg(not(target_arch = "wasm32"))]
mod registry;
#[cfg(not(target_arch = "wasm32"))]
mod sublimation;
#[cfg(not(target_arch = "wasm32"))]
mod thermal;

#[cfg(target_arch = "wasm32")]
mod wasm;

pub use crate::error::{Error, Result, StatusCode};
pub use crate::types::{
    BlackMode, CanvasGeometry, CanvasGeometryRequest, CanvasRect, CmyPlanes, CmykPlanes, Config,
    DitherAlgorithm, FitBasis, IccBackend, IccIntent, PackedBitPlane, PixelFormat, PreviewImage,
    ProfileInfo, RgbImage, RibbonPlaneSpec, T82Options, ThermalChannelParams, ThermalMode,
    ThermalOptions, ThermalResult, YmcPlanes,
};

#[cfg(not(target_arch = "wasm32"))]
pub use crate::codec::Codec;
#[cfg(not(target_arch = "wasm32"))]
pub use crate::color::Color;
#[cfg(not(target_arch = "wasm32"))]
pub use crate::halftone::Halftone;
#[cfg(not(target_arch = "wasm32"))]
pub use crate::image::Image;
#[cfg(not(target_arch = "wasm32"))]
pub use crate::registry::{
    Registry, DEFAULT_NATIVE_VERSION, DEFAULT_REGISTRY, DEFAULT_VARIANT, DEFAULT_VERSION,
};
#[cfg(not(target_arch = "wasm32"))]
pub use crate::sublimation::Sublimation;
#[cfg(not(target_arch = "wasm32"))]
pub use crate::thermal::{Thermal, ThermalEngine};

#[cfg(target_arch = "wasm32")]
pub use crate::wasm::{
    Codec, Color, Colorocket, Halftone, Image, Sublimation, Thermal, DEFAULT_NATIVE_VERSION,
    DEFAULT_REGISTRY, DEFAULT_VARIANT, DEFAULT_VERSION,
};

#[cfg(not(target_arch = "wasm32"))]
mod native_root {
    use std::ffi::{c_char, CStr};
    use std::path::PathBuf;
    use std::sync::Arc;

    use crate::codec::Codec;
    use crate::color::Color;
    use crate::error::{Result, StatusCode};
    use crate::ffi::{c_char_array_to_string, RawLibrary};
    use crate::halftone::Halftone;
    use crate::image::Image;
    use crate::registry::Registry;
    use crate::sublimation::Sublimation;
    use crate::thermal::Thermal;
    use crate::types::Config;

    /// Root handle to a dynamically loaded `libcolorocket` shared library.
    #[derive(Clone)]
    pub struct Colorocket {
        raw: Arc<RawLibrary>,
        library_path: PathBuf,
    }

    impl Colorocket {
        /// Resolve (via local override or built-in [`Registry`]) and dynamically load `libcolorocket`.
        pub fn open(config: Config) -> Result<Self> {
            let library_path = Registry::resolve_library_path(&config)?;
            let raw = Arc::new(RawLibrary::load(&library_path)?);
            Ok(Self { raw, library_path })
        }

        /// Return the resolved filesystem path of the loaded shared library.
        pub fn library_path(&self) -> &std::path::Path {
            &self.library_path
        }

        /// Return the `libcolorocket` library version string (`colorocket_version`).
        pub fn version(&self) -> String {
            let ptr = unsafe { (self.raw.version)() };
            if ptr.is_null() {
                return String::new();
            }
            unsafe { CStr::from_ptr(ptr) }
                .to_string_lossy()
                .into_owned()
        }

        /// Return the thread-local last error message (`colorocket_last_error`).
        pub fn last_error(&self) -> String {
            self.raw.last_error_message()
        }

        /// Return the thread-local last error code (`colorocket_last_error_code`).
        pub fn last_error_code(&self) -> Option<StatusCode> {
            StatusCode::from_raw(self.raw.last_error_code_raw())
        }

        /// Return the UTF-8 directory containing the loaded shared library (`colorocket_module_dir`).
        pub fn module_dir(&self) -> Result<String> {
            let mut buf = [0 as c_char; 4096];
            let rc = unsafe { (self.raw.module_dir)(buf.as_mut_ptr(), buf.len() as i32) };
            self.raw.check(rc)?;
            Ok(c_char_array_to_string(&buf))
        }

        /// General ICC color management namespace (`colorocket_icc_*`).
        pub fn color(&self) -> Color<'_> {
            Color { raw: &self.raw }
        }

        /// General print image processing, EXIF orientation, and canvas geometry namespace (`colorocket_img_*`).
        pub fn image(&self) -> Image<'_> {
            Image { raw: &self.raw }
        }

        /// Halftoning, streaming strip dithering, and 1-bit MSB packing namespace (`colorocket_halftone_*`).
        pub fn halftone(&self) -> Halftone<'_> {
            Halftone { raw: &self.raw }
        }

        /// Print stream compression codecs namespace (`colorocket_codec_*`).
        pub fn codec(&self) -> Codec<'_> {
            Codec { raw: &self.raw }
        }

        /// Dye-sublimation ribbon plane encoding namespace (`colorocket_sublim_*`).
        pub fn sublimation(&self) -> Sublimation<'_> {
            Sublimation { raw: &self.raw }
        }

        /// Proprietary thermal `rgb2cmy` pipeline namespace (`colorocket_thermal_*`).
        pub fn thermal(&self) -> Thermal<'_> {
            Thermal { raw: &self.raw }
        }
    }
}

#[cfg(not(target_arch = "wasm32"))]
pub use crate::native_root::Colorocket;
