use std::ffi::c_char;

use crate::error::{Error, Result};
use crate::ffi::{c_char_array_to_string, ColorocketProfileInfo, RawLibrary};
use crate::types::{CmyPlanes, IccBackend, IccIntent, PreviewImage, ProfileInfo};

/// General ICC color management namespace (`colorocket_icc_*`).
pub struct Color<'a> {
    pub(crate) raw: &'a RawLibrary,
}

impl<'a> Color<'a> {
    /// Probe read-only metadata from an in-memory ICC profile.
    pub fn probe_profile(&self, icc_data: &[u8], backend: IccBackend) -> Result<ProfileInfo> {
        let mut info = ColorocketProfileInfo::default();
        let rc = unsafe {
            (self.raw.icc_probe)(
                icc_data.as_ptr(),
                icc_data.len(),
                backend as i32,
                &mut info,
            )
        };
        self.raw.check(rc)?;
        Ok(ProfileInfo {
            colorspace: c_char_array_to_string(&info.colorspace),
            device_class: c_char_array_to_string(&info.device_class),
            pcs: c_char_array_to_string(&info.pcs),
            description: c_char_array_to_string(&info.description),
            channels: info.channels,
        })
    }

    /// Transform an RGBA8 image from `src_icc` (`None` = built-in sRGB) to `dst_icc`,
    /// preserving the alpha channel byte-for-byte.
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
        backend: IccBackend,
    ) -> Result<Vec<u8>> {
        let expected = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(4))
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        if rgba_in.len() < expected {
            return Err(Error::InvalidArgument(format!(
                "rgba_in too small: expected at least {expected} bytes, got {}",
                rgba_in.len()
            )));
        }

        let (src_ptr, src_len) = match src_icc {
            Some(s) if !s.is_empty() => (s.as_ptr(), s.len()),
            _ => (std::ptr::null(), 0),
        };
        let mut out = vec![0u8; expected];
        let rc = unsafe {
            (self.raw.icc_transform_rgba)(
                src_ptr,
                src_len,
                dst_icc.as_ptr(),
                dst_icc.len(),
                rgba_in.as_ptr(),
                width,
                height,
                intent as i32,
                i32::from(bpc),
                backend as i32,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Reverse-transform planar CMY device channels into sRGB RGB8 for visual preview.
    ///
    /// Uses `dst_icc`'s B2A table (`"icc-reverse"`), falling back to `255 - CMY` (`"1-CMY"`)
    /// when `dst_icc` is `None`/empty or lacks a reverse B2A transform.
    pub fn cmy_to_srgb_preview(
        &self,
        dst_icc: Option<&[u8]>,
        cmy: &CmyPlanes,
        backend: IccBackend,
    ) -> Result<PreviewImage> {
        let plane_len = (cmy.width as usize)
            .checked_mul(cmy.height as usize)
            .ok_or_else(|| Error::InvalidArgument("CMY dimensions overflow".to_owned()))?;
        if cmy.c.len() < plane_len || cmy.m.len() < plane_len || cmy.y.len() < plane_len {
            return Err(Error::InvalidArgument(format!(
                "CMY planes too small: expected {plane_len} bytes each"
            )));
        }
        let rgb_len = plane_len
            .checked_mul(3)
            .ok_or_else(|| Error::InvalidArgument("RGB output size overflow".to_owned()))?;

        let (dst_ptr, dst_len) = match dst_icc {
            Some(d) if !d.is_empty() => (d.as_ptr(), d.len()),
            _ => (std::ptr::null(), 0),
        };
        let mut rgb = vec![0u8; rgb_len];
        let mut method_buf = [0 as c_char; 64];
        let rc = unsafe {
            (self.raw.icc_cmy_to_srgb_preview)(
                dst_ptr,
                dst_len,
                cmy.c.as_ptr(),
                cmy.m.as_ptr(),
                cmy.y.as_ptr(),
                cmy.width,
                cmy.height,
                backend as i32,
                rgb.as_mut_ptr(),
                rgb.len(),
                method_buf.as_mut_ptr(),
                method_buf.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(PreviewImage {
            rgb,
            width: cmy.width,
            height: cmy.height,
            method: c_char_array_to_string(&method_buf),
        })
    }
}
