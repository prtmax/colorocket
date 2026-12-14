use crate::error::{Error, Result};
use crate::ffi::{ColorocketBuffer, ColorocketPackedBitPlane, RawLibrary};
use crate::types::{DitherAlgorithm, PackedBitPlane};

/// Halftoning, streaming strip dithering, and 1-bit MSB packing namespace (`colorocket_halftone_*`).
pub struct Halftone<'a> {
    pub(crate) raw: &'a RawLibrary,
}

impl<'a> Halftone<'a> {
    /// Dither a full raster image using `algo`.
    pub fn dither(
        &self,
        algo: DitherAlgorithm,
        buf_in: &[u8],
        width: u32,
        height: u32,
        channels: u8,
        threshold: u8,
    ) -> Result<Vec<u8>> {
        let len = (width as usize)
            .checked_mul(height as usize)
            .and_then(|n| n.checked_mul(channels as usize))
            .ok_or_else(|| Error::InvalidArgument("dither dimensions overflow".to_owned()))?;
        if buf_in.len() < len {
            return Err(Error::InvalidArgument(format!(
                "buf_in too small: expected at least {len} bytes, got {}",
                buf_in.len()
            )));
        }
        let mut out = vec![0u8; len];
        let rc = unsafe {
            (self.raw.halftone_dither)(
                algo as i32,
                buf_in.as_ptr(),
                width,
                height,
                channels,
                threshold,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Streaming strip-based dithering.
    ///
    /// When `has_next_row` is `true`, `buf_in` must hold `(rows + 1) * width * channels` bytes
    /// and the returned buffer also has `(rows + 1) * width * channels` bytes.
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
        let total_rows = (rows as usize) + usize::from(has_next_row);
        let len = total_rows
            .checked_mul(width as usize)
            .and_then(|n| n.checked_mul(channels as usize))
            .ok_or_else(|| Error::InvalidArgument("dither_strip dimensions overflow".to_owned()))?;
        if buf_in.len() < len {
            return Err(Error::InvalidArgument(format!(
                "buf_in too small: expected at least {len} bytes, got {}",
                buf_in.len()
            )));
        }
        let (carry_ptr, carry_len) = match carry_err_row {
            Some(slice) if !slice.is_empty() => (slice.as_mut_ptr(), slice.len()),
            _ => (std::ptr::null_mut(), 0),
        };
        let mut out = vec![0u8; len];
        let rc = unsafe {
            (self.raw.halftone_dither_strip)(
                algo as i32,
                buf_in.as_ptr(),
                width,
                rows,
                i32::from(has_next_row),
                channels,
                threshold,
                row_offset,
                carry_ptr,
                carry_len,
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Pack an 8-bit grayscale channel into an MSB-first 1-bit `PackedBitPlane`.
    pub fn pack_bits_msb(
        &self,
        channel_in: &[u8],
        width: u32,
        rows: u32,
        threshold: u8,
    ) -> Result<PackedBitPlane> {
        let expected = (width as usize)
            .checked_mul(rows as usize)
            .ok_or_else(|| Error::InvalidArgument("pack_bits_msb dimensions overflow".to_owned()))?;
        if channel_in.len() < expected {
            return Err(Error::InvalidArgument(format!(
                "channel_in too small: expected at least {expected} bytes, got {}",
                channel_in.len()
            )));
        }
        let mut raw_plane = ColorocketPackedBitPlane::default();
        let rc = unsafe {
            (self.raw.halftone_pack_bits_msb)(
                channel_in.as_ptr(),
                width,
                rows,
                threshold,
                &mut raw_plane,
            )
        };
        self.raw.check(rc)?;
        let packed_bits = self.raw.take_buffer(raw_plane.packed_bits);
        Ok(PackedBitPlane {
            packed_bits,
            aligned_width: raw_plane.aligned_width,
            stride: raw_plane.stride,
            rows: raw_plane.rows,
            dot_count: raw_plane.dot_count,
        })
    }

    /// Unpack an MSB-first 1-bit `PackedBitPlane` back into an 8-bit (`0`/`255`) channel.
    pub fn unpack_bits_msb(&self, plane: &PackedBitPlane, width: u32) -> Result<Vec<u8>> {
        let out_len = (width as usize)
            .checked_mul(plane.rows as usize)
            .ok_or_else(|| Error::InvalidArgument("unpack_bits_msb size overflow".to_owned()))?;
        let raw_plane = ColorocketPackedBitPlane {
            packed_bits: ColorocketBuffer {
                data: plane.packed_bits.as_ptr() as *mut u8,
                len: plane.packed_bits.len(),
            },
            aligned_width: plane.aligned_width,
            stride: plane.stride,
            rows: plane.rows,
            dot_count: plane.dot_count,
        };
        let mut out = vec![0u8; out_len];
        let rc = unsafe {
            (self.raw.halftone_unpack_bits_msb)(&raw_plane, width, out.as_mut_ptr(), out.len())
        };
        self.raw.check(rc)?;
        Ok(out)
    }
}
