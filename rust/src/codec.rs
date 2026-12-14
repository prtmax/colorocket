use crate::error::{Error, Result};
use crate::ffi::{ColorocketBuffer, RawLibrary};
use crate::types::T82Options;

/// Print stream compression codecs namespace (`colorocket_codec_*`: ITU-T T.82 / JBIG-1 and LZO1X).
pub struct Codec<'a> {
    pub(crate) raw: &'a RawLibrary,
}

impl<'a> Codec<'a> {
    /// Encode a 1-bit MSB-packed band into an ITU-T T.82 (JBIG-1) raw band payload.
    pub fn t82_encode_band(
        &self,
        packed_bits: &[u8],
        aligned_width: u32,
        rows: u32,
        options: T82Options,
    ) -> Result<Vec<u8>> {
        let mut out_buf = ColorocketBuffer::default();
        let rc = unsafe {
            (self.raw.codec_t82_encode_band)(
                packed_bits.as_ptr(),
                packed_bits.len(),
                aligned_width,
                rows,
                options.bits(),
                &mut out_buf,
            )
        };
        if rc != crate::ffi::COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }

    /// Decode an ITU-T T.82 (JBIG-1) raw band payload back into a 1-bit MSB-packed buffer.
    pub fn t82_decode_band(
        &self,
        jbig_payload: &[u8],
        aligned_width: u32,
        rows: u32,
        options: T82Options,
    ) -> Result<Vec<u8>> {
        let stride = (aligned_width as usize).div_ceil(8);
        let out_size = stride
            .checked_mul(rows as usize)
            .ok_or_else(|| Error::InvalidArgument("t82_decode_band size overflow".to_owned()))?;
        let mut out = vec![0u8; out_size];
        let rc = unsafe {
            (self.raw.codec_t82_decode_band)(
                jbig_payload.as_ptr(),
                jbig_payload.len(),
                aligned_width,
                rows,
                options.bits(),
                out.as_mut_ptr(),
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }

    /// Compress an arbitrary byte slice with LZO1X.
    pub fn lzo1x_compress(&self, input: &[u8]) -> Result<Vec<u8>> {
        let mut out_buf = ColorocketBuffer::default();
        let ptr = if input.is_empty() {
            std::ptr::null()
        } else {
            input.as_ptr()
        };
        let rc = unsafe { (self.raw.codec_lzo1x_compress)(ptr, input.len(), &mut out_buf) };
        if rc != crate::ffi::COLOROCKET_OK {
            let _ = self.raw.take_buffer(out_buf);
            return Err(self.raw.check(rc).unwrap_err());
        }
        Ok(self.raw.take_buffer(out_buf))
    }

    /// Decompress an LZO1X-compressed stream into a buffer of `expected_len` bytes.
    pub fn lzo1x_decompress(&self, input: &[u8], expected_len: usize) -> Result<Vec<u8>> {
        let mut out = vec![0u8; expected_len];
        let out_ptr = if expected_len == 0 {
            std::ptr::null_mut()
        } else {
            out.as_mut_ptr()
        };
        let rc = unsafe {
            (self.raw.codec_lzo1x_decompress)(
                input.as_ptr(),
                input.len(),
                expected_len,
                out_ptr,
                out.len(),
            )
        };
        self.raw.check(rc)?;
        Ok(out)
    }
}
