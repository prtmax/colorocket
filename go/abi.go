//go:build !wasm

package colorocket

import (
	"bytes"
	"unsafe"

	"github.com/ebitengine/purego"
)

// C ABI struct mirrors matching c/include/colorocket/colorocket.h.

type cBuffer struct {
	data *byte
	len  uintptr
}

type cPackedBitPlane struct {
	packedBits   cBuffer
	alignedWidth uint32
	stride       uint32
	rows         uint32
	dotCount     uint32
}

type cProfileInfo struct {
	colorspace  [16]byte
	deviceClass [16]byte
	pcs         [16]byte
	description [256]byte
	channels    uint32
}

type cCanvasGeometryRequest struct {
	paperWidthMM  float64
	paperHeightMM float64
	dpiX          int32
	dpiY          int32
	borderless    int32
	nup           int32
	srcWidth      int32
	srcHeight     int32
	roundPageDims int32
}

type cCanvasRect struct {
	x      int32
	y      int32
	width  int32
	height int32
}

type cCanvasGeometry struct {
	pageWidthPx    int32
	pageHeightPx   int32
	alignedWidthPx int32
	canvasWidthPx  int32
	canvasHeightPx int32
	nupCols        int32
	nupRows        int32
	nupSlots       int32
	printableRect  cCanvasRect
	slotCount      uint32
	slotRects      [MaxNupSlots]cCanvasRect
	rotateSource   int32
}

type cRibbonPlaneSpec struct {
	printSide  int32
	width      uint32
	height     uint32
	ribbonType int32
	printMode  int32
	halfOffset int32
}

type cThermal struct {
	enabled   int32
	mode      int32
	weight    float64
	keepRatio float64
	up3       float64
	up2       float64
	up2s      float64
	up1       float64
	up1s      float64
	cur       float64
	dn        float64
}

type cThermalOptions struct {
	structSize             uint32
	abiVersion             uint32
	frameWidth             int32
	frameHeight            int32
	fitEnabled             int32
	fitBasis               int32
	rotateLandscape        int32
	paperRGB               [3]uint8
	_reserved0             uint8
	sharpenEnabled         int32
	sharpenRadius          int32
	sharpenThreshold       int32
	sharpenAmount          float64
	sharpenSigma           float64
	srcProfile             *byte
	dstProfile             *byte
	intent                 int32
	blackPointCompensation int32
	noPrecalc              int32
	blackMode              int32
	blackWeight            [3]float64
	lutEnabled             int32
	channelOrder           [3]int32
	lutFile                *byte
	thermal                [3]cThermal
}

// nativeLib holds dynamically bound function pointers for all 42 C ABI symbols.
type nativeLib struct {
	handle uintptr

	// Core / Memory (5)
	version       func() *byte
	lastError     func() *byte
	lastErrorCode func() int32
	moduleDir     func(buf *byte, bufSize int32) int32
	bufferFree    func(buf *cBuffer)

	// General ICC (3)
	iccProbe            func(iccData *byte, iccLen uintptr, backend int32, outInfo *cProfileInfo) int32
	iccTransformRgba    func(srcICC *byte, srcICCLen uintptr, dstICC *byte, dstICCLen uintptr, rgbaIn *byte, width, height uint32, intent, bpc, backend int32, rgbaOut *byte, rgbaOutSize uintptr) int32
	iccCmyToSrgbPreview func(dstICC *byte, dstICCLen uintptr, c, m, y *byte, width, height uint32, backend int32, rgbOut *byte, rgbOutSize uintptr, methodBuf *byte, methodBufSize uintptr) int32

	// General Image & Geometry (8)
	imgRgbaToRgbWhite       func(rgbaIn *byte, pixelCount uintptr, rgbOut *byte, rgbOutSize uintptr) int32
	imgRgbToCmykPlanes      func(rgbIn *byte, width, height uint32, outC, outM, outY, outK *byte, planeSize uintptr) int32
	imgRgbToCmyPlanes       func(rgbIn *byte, width, height uint32, outC, outM, outY *byte, planeSize uintptr) int32
	imgRgbToMonoDarkness    func(rgbIn *byte, width, height uint32, outK *byte, outSize uintptr) int32
	imgVerticalLineBeautify func(rgbaIn *byte, width, height uint32, rgbaOut *byte, rgbaOutSize uintptr) int32
	imgCanvasGeometry       func(req *cCanvasGeometryRequest, outGeom *cCanvasGeometry) int32
	imgExifOrientation      func(data *byte, size uintptr, orientation *int32) int32
	imgApplyOrientation     func(rgb *byte, w, h, orientation int32, out *byte, outSize uintptr, outW, outH *int32) int32

	// Halftoning & Bit Packing (4)
	halftoneDither        func(algo int32, bufIn *byte, width, height uint32, channels, threshold uint8, bufOut *byte, bufOutSize uintptr) int32
	halftoneDitherStrip   func(algo int32, bufIn *byte, width, rows uint32, hasNextRow int32, channels, threshold uint8, rowOffset uint32, carryErrRow *int32, carryErrLen uintptr, bufOut *byte, bufOutSize uintptr) int32
	halftonePackBitsMsb   func(channelIn *byte, width, rows uint32, threshold uint8, outPlane *cPackedBitPlane) int32
	halftoneUnpackBitsMsb func(plane *cPackedBitPlane, width uint32, outChannel *byte, outSize uintptr) int32

	// Print Compression Codecs (4)
	codecT82EncodeBand   func(packedBits *byte, packedLen uintptr, alignedWidth, rows, options uint32, outBuf *cBuffer) int32
	codecT82DecodeBand   func(jbigPayload *byte, jbigLen uintptr, alignedWidth, rows, options uint32, outPacked *byte, outSize uintptr) int32
	codecLzo1xCompress   func(input *byte, inputLen uintptr, outBuf *cBuffer) int32
	codecLzo1xDecompress func(input *byte, inputLen, expectedLen uintptr, outBuf *byte, outSize uintptr) int32

	// Sublimation Planes (5)
	sublimEncodeYmc    func(rgba *byte, width, height uint32, outY, outM, outC *byte, planeSize uintptr) int32
	sublimEncodeKPlane func(gray *byte, width, height uint32, outBuf *cBuffer) int32
	sublimEncodeOPlane func(spec *cRibbonPlaneSpec, outBuf *cBuffer) int32
	sublimEncodeSPlane func(gray *byte, grayLen uintptr, spec *cRibbonPlaneSpec, outBuf *cBuffer) int32
	sublimEncodeWPlane func(gray *byte, grayLen uintptr, spec *cRibbonPlaneSpec, outBuf *cBuffer) int32

	// Proprietary Thermal rgb2cmy (13)
	thermalOptionsInit       func(opt *cThermalOptions)
	thermalOptionsInitEx     func(opt *cThermalOptions, structSize uintptr)
	thermalCreate            func(opt *cThermalOptions) uintptr
	thermalCreateEx          func(opt *cThermalOptions, srcICC *byte, srcICCSize uintptr, dstICC *byte, dstICCSize uintptr, out *uintptr) int32
	thermalCreateWithBackend func(opt *cThermalOptions, srcICC *byte, srcICCSize uintptr, dstICC *byte, dstICCSize uintptr, backend int32, out *uintptr) int32
	thermalDestroy           func(e uintptr)
	thermalDescribe          func(e uintptr) *byte
	thermalNotes             func(e uintptr) *byte
	thermalOutSize           func(e uintptr, inW, inH int32, outW, outH *int32) int32
	thermalRun               func(e uintptr, rgb *byte, w, h int32, out *byte, outSize uintptr, outW, outH *int32) int32
	thermalRunEx             func(e uintptr, pixels *byte, w, h int32, stride uintptr, pixelFormat int32, out *byte, outSize uintptr, outW, outH *int32) int32
	thermalPreview           func(e uintptr, planes *byte, w, h int32, rgbOut *byte, rgbOutSize uintptr, methodBuf *byte, methodBufSize uintptr) int32
	thermalConvert           func(opt *cThermalOptions, rgb *byte, w, h int32, out *byte, outSize uintptr, outW, outH *int32) int32
}

func bindNativeLib(handle uintptr) *nativeLib {
	n := &nativeLib{handle: handle}

	// Core / Memory
	purego.RegisterLibFunc(&n.version, handle, "colorocket_version")
	purego.RegisterLibFunc(&n.lastError, handle, "colorocket_last_error")
	purego.RegisterLibFunc(&n.lastErrorCode, handle, "colorocket_last_error_code")
	purego.RegisterLibFunc(&n.moduleDir, handle, "colorocket_module_dir")
	purego.RegisterLibFunc(&n.bufferFree, handle, "colorocket_buffer_free")

	// General ICC
	purego.RegisterLibFunc(&n.iccProbe, handle, "colorocket_icc_probe")
	purego.RegisterLibFunc(&n.iccTransformRgba, handle, "colorocket_icc_transform_rgba")
	purego.RegisterLibFunc(&n.iccCmyToSrgbPreview, handle, "colorocket_icc_cmy_to_srgb_preview")

	// General Image & Geometry
	purego.RegisterLibFunc(&n.imgRgbaToRgbWhite, handle, "colorocket_img_rgba_to_rgb_white")
	purego.RegisterLibFunc(&n.imgRgbToCmykPlanes, handle, "colorocket_img_rgb_to_cmyk_planes")
	purego.RegisterLibFunc(&n.imgRgbToCmyPlanes, handle, "colorocket_img_rgb_to_cmy_planes")
	purego.RegisterLibFunc(&n.imgRgbToMonoDarkness, handle, "colorocket_img_rgb_to_mono_darkness")
	purego.RegisterLibFunc(&n.imgVerticalLineBeautify, handle, "colorocket_img_vertical_line_beautify")
	purego.RegisterLibFunc(&n.imgCanvasGeometry, handle, "colorocket_img_canvas_geometry")
	purego.RegisterLibFunc(&n.imgExifOrientation, handle, "colorocket_img_exif_orientation")
	purego.RegisterLibFunc(&n.imgApplyOrientation, handle, "colorocket_img_apply_orientation")

	// Halftoning & Bit Packing
	purego.RegisterLibFunc(&n.halftoneDither, handle, "colorocket_halftone_dither")
	purego.RegisterLibFunc(&n.halftoneDitherStrip, handle, "colorocket_halftone_dither_strip")
	purego.RegisterLibFunc(&n.halftonePackBitsMsb, handle, "colorocket_halftone_pack_bits_msb")
	purego.RegisterLibFunc(&n.halftoneUnpackBitsMsb, handle, "colorocket_halftone_unpack_bits_msb")

	// Print Compression Codecs
	purego.RegisterLibFunc(&n.codecT82EncodeBand, handle, "colorocket_codec_t82_encode_band")
	purego.RegisterLibFunc(&n.codecT82DecodeBand, handle, "colorocket_codec_t82_decode_band")
	purego.RegisterLibFunc(&n.codecLzo1xCompress, handle, "colorocket_codec_lzo1x_compress")
	purego.RegisterLibFunc(&n.codecLzo1xDecompress, handle, "colorocket_codec_lzo1x_decompress")

	// Sublimation Planes
	purego.RegisterLibFunc(&n.sublimEncodeYmc, handle, "colorocket_sublim_encode_ymc")
	purego.RegisterLibFunc(&n.sublimEncodeKPlane, handle, "colorocket_sublim_encode_k_plane")
	purego.RegisterLibFunc(&n.sublimEncodeOPlane, handle, "colorocket_sublim_encode_o_plane")
	purego.RegisterLibFunc(&n.sublimEncodeSPlane, handle, "colorocket_sublim_encode_s_plane")
	purego.RegisterLibFunc(&n.sublimEncodeWPlane, handle, "colorocket_sublim_encode_w_plane")

	// Proprietary Thermal rgb2cmy
	purego.RegisterLibFunc(&n.thermalOptionsInit, handle, "colorocket_thermal_options_init")
	purego.RegisterLibFunc(&n.thermalOptionsInitEx, handle, "colorocket_thermal_options_init_ex")
	purego.RegisterLibFunc(&n.thermalCreate, handle, "colorocket_thermal_create")
	purego.RegisterLibFunc(&n.thermalCreateEx, handle, "colorocket_thermal_create_ex")
	purego.RegisterLibFunc(&n.thermalCreateWithBackend, handle, "colorocket_thermal_create_with_backend")
	purego.RegisterLibFunc(&n.thermalDestroy, handle, "colorocket_thermal_destroy")
	purego.RegisterLibFunc(&n.thermalDescribe, handle, "colorocket_thermal_describe")
	purego.RegisterLibFunc(&n.thermalNotes, handle, "colorocket_thermal_notes")
	purego.RegisterLibFunc(&n.thermalOutSize, handle, "colorocket_thermal_out_size")
	purego.RegisterLibFunc(&n.thermalRun, handle, "colorocket_thermal_run")
	purego.RegisterLibFunc(&n.thermalRunEx, handle, "colorocket_thermal_run_ex")
	purego.RegisterLibFunc(&n.thermalPreview, handle, "colorocket_thermal_preview")
	purego.RegisterLibFunc(&n.thermalConvert, handle, "colorocket_thermal_convert")

	return n
}

func (n *nativeLib) errFromCode(code int32) error {
	msg := cStringToGo(n.lastError())
	return &Error{Code: ErrorCode(code), Message: msg}
}

func (n *nativeLib) copyAndFreeBuffer(buf *cBuffer) []byte {
	defer n.bufferFree(buf)
	if buf.data == nil || buf.len == 0 {
		return []byte{}
	}
	src := unsafe.Slice(buf.data, int(buf.len))
	out := make([]byte, len(src))
	copy(out, src)
	return out
}

func cStringToGo(p *byte) string {
	if p == nil {
		return ""
	}
	const maxLen = 1 << 20
	buf := unsafe.Slice(p, maxLen)
	for i, b := range buf {
		if b == 0 {
			return string(buf[:i])
		}
	}
	return ""
}

func cFixedBytesToString(b []byte) string {
	if idx := bytes.IndexByte(b, 0); idx >= 0 {
		return string(b[:idx])
	}
	return string(b)
}

func cStrBytes(s string) []byte {
	if s == "" {
		return nil
	}
	b := make([]byte, len(s)+1)
	copy(b, s)
	return b
}

func byteSlicePtr(b []byte) *byte {
	if len(b) == 0 {
		return nil
	}
	return &b[0]
}

func int32SlicePtr(s []int32) *int32 {
	if len(s) == 0 {
		return nil
	}
	return &s[0]
}

func boolToInt32(b bool) int32 {
	if b {
		return 1
	}
	return 0
}
