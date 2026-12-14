use std::ffi::c_void;

use crate::error::{Error, Result};
use crate::ffi::{
    ColorocketCanvasGeometry, ColorocketCanvasGeometryRequest, RawLibrary, COLOROCKET_MAX_NUP_SLOTS,
};
use crate::types::{
    CanvasGeometry, CanvasGeometryRequest, CanvasRect, CmyPlanes, CmykPlanes, RgbImage,
};

/// General print image processing, EXIF orientation, and canvas geometry namespace (`colorocket_img_*`).
pub struct Image<'a> {
    pub(crate) raw: &'a RawLibrary,
}

impl<'a> Image<'a> {
    /// Composite `pixel_count` RGBA8 pixels onto an opaque white background and return RGB8 bytes.
    pub fn rgba_to_rgb_white(&self, rgba_in: &[u8], pixel_count: usize) -> Result<Vec<u8>> {
        let expected_in = pixel_count
            .checked_mul(4)
            .ok_or_else(|| Error::InvalidArgument("pixel_count overflow".to_owned()))?;
        let out_len = pixel_count
            .checked_mul(3)
            .ok_or_else(|| Error::InvalidArgument("RGB output size overflow".to_owned()))?;
        if rgba_in.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgba_in too small: expected at least {expected_in} bytes, got {}",
                rgba_in.len()
            )));
        }
        let mut out = vec![0u8; out_len];
        let rc = unsafe {
            (self.raw.img_rgba_to_rgb_white)(
                rgba_in.as_ptr(),
                pixel_count,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Separate an RGB8 image into four 8-bit CMYK planes (`width * height` bytes each).
    pub fn rgb_to_cmyk_planes(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<CmykPlanes> {
        let plane_len = (width as usize)
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        let expected_in = plane_len
            .checked_mul(3)
            .ok_or_else(|| Error::InvalidArgument("RGB input size overflow".to_owned()))?;
        if rgb_in.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgb_in too small: expected at least {expected_in} bytes, got {}",
                rgb_in.len()
            )));
        }
        let mut c = vec![0u8; plane_len];
        let mut m = vec![0u8; plane_len];
        let mut y = vec![0u8; plane_len];
        let mut k = vec![0u8; plane_len];
        let rc = unsafe {
            (self.raw.img_rgb_to_cmyk_planes)(
                rgb_in.as_ptr(),
                width,
                height,
                c.as_mut_ptr(),
                m.as_mut_ptr(),
                y.as_mut_ptr(),
                k.as_mut_ptr(),
                plane_len,
            )
        };
        self.raw.check(rc)?;
        Ok(CmykPlanes {
            c,
            m,
            y,
            k,
            width,
            height,
        })
    }

    /// Separate an RGB8 image into three 8-bit CMY planes (`width * height` bytes each).
    pub fn rgb_to_cmy_planes(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<CmyPlanes> {
        let plane_len = (width as usize)
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        let expected_in = plane_len
            .checked_mul(3)
            .ok_or_else(|| Error::InvalidArgument("RGB input size overflow".to_owned()))?;
        if rgb_in.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgb_in too small: expected at least {expected_in} bytes, got {}",
                rgb_in.len()
            )));
        }
        let mut c = vec![0u8; plane_len];
        let mut m = vec![0u8; plane_len];
        let mut y = vec![0u8; plane_len];
        let rc = unsafe {
            (self.raw.img_rgb_to_cmy_planes)(
                rgb_in.as_ptr(),
                width,
                height,
                c.as_mut_ptr(),
                m.as_mut_ptr(),
                y.as_mut_ptr(),
                plane_len,
            )
        };
        self.raw.check(rc)?;
        Ok(CmyPlanes {
            c,
            m,
            y,
            width,
            height,
        })
    }

    /// Convert an RGB8 image into an 8-bit monochrome darkness plane (`255 - Rec.601 luma`).
    pub fn rgb_to_mono_darkness(&self, rgb_in: &[u8], width: u32, height: u32) -> Result<Vec<u8>> {
        let plane_len = (width as usize)
            .checked_mul(height as usize)
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        let expected_in = plane_len
            .checked_mul(3)
            .ok_or_else(|| Error::InvalidArgument("RGB input size overflow".to_owned()))?;
        if rgb_in.len() < expected_in {
            return Err(Error::InvalidArgument(format!(
                "rgb_in too small: expected at least {expected_in} bytes, got {}",
                rgb_in.len()
            )));
        }
        let mut out = vec![0u8; plane_len];
        let rc = unsafe {
            (self.raw.img_rgb_to_mono_darkness)(
                rgb_in.as_ptr(),
                width,
                height,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Thicken isolated 1-pixel vertical opaque black lines in an RGBA8 buffer.
    pub fn vertical_line_beautify(
        &self,
        rgba_in: &[u8],
        width: u32,
        height: u32,
    ) -> Result<Vec<u8>> {
        let len = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(4))
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        if rgba_in.len() < len {
            return Err(Error::InvalidArgument(format!(
                "rgba_in too small: expected at least {len} bytes, got {}",
                rgba_in.len()
            )));
        }
        let mut out = vec![0u8; len];
        let rc = unsafe {
            (self.raw.img_vertical_line_beautify)(
                rgba_in.as_ptr(),
                width,
                height,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Compute N-up and borderless/bordered print canvas geometry.
    pub fn compute_canvas_geometry(
        &self,
        req: &CanvasGeometryRequest,
    ) -> Result<CanvasGeometry> {
        let raw_req = ColorocketCanvasGeometryRequest {
            paper_width_mm: req.paper_width_mm,
            paper_height_mm: req.paper_height_mm,
            dpi_x: req.dpi_x,
            dpi_y: req.dpi_y,
            borderless: i32::from(req.borderless),
            nup: req.nup,
            src_width: req.src_width,
            src_height: req.src_height,
            round_page_dims: i32::from(req.round_page_dims),
        };
        let mut raw_geom = ColorocketCanvasGeometry::default();
        let rc = unsafe { (self.raw.img_canvas_geometry)(&raw_req, &mut raw_geom) };
        self.raw.check(rc)?;

        let slot_count = (raw_geom.slot_count as usize).min(COLOROCKET_MAX_NUP_SLOTS);
        let slot_rects = raw_geom.slot_rects[..slot_count]
            .iter()
            .map(|r| CanvasRect {
                x: r.x,
                y: r.y,
                width: r.width,
                height: r.height,
            })
            .collect();

        Ok(CanvasGeometry {
            page_width_px: raw_geom.page_width_px,
            page_height_px: raw_geom.page_height_px,
            aligned_width_px: raw_geom.aligned_width_px,
            canvas_width_px: raw_geom.canvas_width_px,
            canvas_height_px: raw_geom.canvas_height_px,
            nup_cols: raw_geom.nup_cols,
            nup_rows: raw_geom.nup_rows,
            nup_slots: raw_geom.nup_slots,
            printable_rect: CanvasRect {
                x: raw_geom.printable_rect.x,
                y: raw_geom.printable_rect.y,
                width: raw_geom.printable_rect.width,
                height: raw_geom.printable_rect.height,
            },
            slot_rects,
            rotate_source: raw_geom.rotate_source != 0,
        })
    }

    /// Extract EXIF orientation (`1..=8`) from encoded image bytes (JPEG/TIFF/PNG).
    pub fn exif_orientation(&self, data: &[u8]) -> Result<u8> {
        let mut orientation: i32 = 1;
        let ptr = if data.is_empty() {
            std::ptr::null()
        } else {
            data.as_ptr() as *const c_void
        };
        let rc = unsafe { (self.raw.img_exif_orientation)(ptr, data.len(), &mut orientation) };
        self.raw.check(rc)?;
        Ok(orientation as u8)
    }

    /// Apply EXIF orientation (`1..=8`) to a tightly packed RGB8 image.
    pub fn apply_orientation(
        &self,
        rgb: &[u8],
        width: u32,
        height: u32,
        orientation: u8,
    ) -> Result<RgbImage> {
        let len = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(3))
            .ok_or_else(|| Error::InvalidArgument("image dimensions overflow".to_owned()))?;
        if rgb.len() < len {
            return Err(Error::InvalidArgument(format!(
                "rgb too small: expected at least {len} bytes, got {}",
                rgb.len()
            )));
        }
        let mut out = vec![0u8; len];
        let mut out_w: i32 = 0;
        let mut out_h: i32 = 0;
        let rc = unsafe {
            (self.raw.img_apply_orientation)(
                rgb.as_ptr(),
                width as i32,
                height as i32,
                orientation as i32,
                out.as_mut_ptr(),
                out.len(),
                &mut out_w,
                &mut out_h,
            )
        };
        self.raw.check(rc)?;
        Ok(RgbImage {
            data: out,
            width: out_w as u32,
            height: out_h as u32,
        })
    }
}
