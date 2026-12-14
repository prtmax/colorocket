use crate::error::{Error, Result};
use crate::ffi::{ColorocketBuffer, ColorocketRibbonPlaneSpec, RawLibrary, COLOROCKET_OK};
use crate::types::{RibbonPlaneSpec, YmcPlanes};

/// Dye-sublimation ribbon plane encoding namespace (`colorocket_sublim_*`).
pub struct Sublimation<'a> {
    pub(crate) raw: &'a RawLibrary,
}

impl<'a> Sublimation<'a> {
    /// Encode an opaque RGBA8 image into column-major dye-sublimation Y, M, and C planes.
    pub fn encode_ymc(&self, rgba: &[u8], width: u32, height: u32) -> Result<YmcPlanes> {
        let plane_len = (width as usize)
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("sublimation dimensions overflow".to_owned()))?;
        let expected_in = plane_len
            .checked_mul(4)
            .ok_or_else(|| Error::InvalidArgument("RGBA input size overflow".to_owned()))?;
        if rgba.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgba too small: expected at least {expected_in} bytes, got {}",
                rgba.len()
            )));
        }
        let mut y = vec![0u8; plane_len];
        let mut m = vec![0u8; plane_len];
        let mut c = vec![0u8; plane_len];
        let rc = unsafe {
            (self.raw.sublim_encode_ymc)(
                rgba.as_ptr(),
                width,
                height,
                y.as_mut_ptr(),
                m.as_mut_ptr(),
                c.as_mut_ptr(),
                plane_len,
            )
        };
        self.raw.check(rc)?;
        Ok(YmcPlanes {
            y,
            m,
            c,
            width,
            height,
        })
    }

    /// Encode an 8-bit grayscale mask into a column-major LZO1X-compressed sublimation K plane.
    pub fn encode_k_plane(&self, gray: &[u8], width: u32, height: u32) -> Result<Vec<u8>> {
        let expected = (width as usize)
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("sublimation dimensions overflow".to_owned()))?;
        if gray.len() < expected {
            return Err(Error::InvalidArgument(format!(
                "gray too small: expected at least {expected} bytes, got {}",
                gray.len()
            )));
        }
        let mut out_buf = ColorocketBuffer::default();
        let rc = unsafe {
            (self.raw.sublim_encode_k_plane)(gray.as_ptr(), width, height, &mut out_buf)
        };
        if rc != COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }

    /// Encode a solid overcoat (O) ribbon plane.
    pub fn encode_o_plane(&self, spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let raw_spec = to_raw_spec(spec);
        let mut out_buf = ColorocketBuffer::default();
        let rc = unsafe { (self.raw.sublim_encode_o_plane)(&raw_spec, &mut out_buf) };
        if rc != COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }

    /// Encode a silver (S) ribbon plane from an 8-bit grayscale mask.
    pub fn encode_s_plane(&self, gray: &[u8], spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let raw_spec = to_raw_spec(spec);
        let mut out_buf = ColorocketBuffer::default();
        let rc = unsafe {
            (self.raw.sublim_encode_s_plane)(gray.as_ptr(), gray.len(), &raw_spec, &mut out_buf)
        };
        if rc != COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }

    /// Encode a white (W) ribbon plane from an 8-bit grayscale mask.
    pub fn encode_w_plane(&self, gray: &[u8], spec: &RibbonPlaneSpec) -> Result<Vec<u8>> {
        let raw_spec = to_raw_spec(spec);
        let mut out_buf = ColorocketBuffer::default();
        let rc = unsafe {
            (self.raw.sublim_encode_w_plane)(gray.as_ptr(), gray.len(), &raw_spec, &mut out_buf)
        };
        if rc != COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }
}

fn to_raw_spec(spec: &RibbonPlaneSpec) -> ColorocketRibbonPlaneSpec {
    ColorocketRibbonPlaneSpec {
        print_side: spec.print_side,
        width: spec.width,
        height: spec.height,
        ribbon_type: spec.ribbon_type,
        print_mode: spec.print_mode,
        half_offset: spec.half_offset,
    }
}
