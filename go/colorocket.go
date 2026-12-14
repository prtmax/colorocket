//go:build !wasm

// Package colorocket provides zero-cgo Go bindings over the colorocket C ABI (`libcolorocket`)
// using runtime dynamic loading via github.com/ebitengine/purego.
package colorocket

import (
	"fmt"
	"runtime"
	"sync"
	"unsafe"
)

// Colorocket is the root handle to a dynamically loaded libcolorocket instance,
// exposing all six isolated API namespaces.
type Colorocket struct {
	Color       *ColorAPI
	Image       *ImageAPI
	Halftone    *HalftoneAPI
	Codec       *CodecAPI
	Sublimation *SublimationAPI
	Thermal     *ThermalAPI

	libPath string
	native  *nativeLib
	mu      sync.Mutex
	closed  bool
}

// Open resolves (downloading and SHA-256 verifying via EnsureLibrary if needed)
// and dynamically loads libcolorocket at runtime with zero cgo dependency.
func Open(cfg Config) (*Colorocket, error) {
	libPath, err := resolveLibPath(cfg)
	if err != nil {
		return nil, err
	}
	handle, err := openLibrary(libPath)
	if err != nil {
		return nil, fmt.Errorf("failed to load libcolorocket from %q: %w", libPath, err)
	}
	native := bindNativeLib(handle)
	c := &Colorocket{
		libPath: libPath,
		native:  native,
	}
	c.Color = &ColorAPI{n: native}
	c.Image = &ImageAPI{n: native}
	c.Halftone = &HalftoneAPI{n: native}
	c.Codec = &CodecAPI{n: native}
	c.Sublimation = &SublimationAPI{n: native}
	c.Thermal = &ThermalAPI{n: native}
	return c, nil
}

// Version returns the native libcolorocket version string.
func (c *Colorocket) Version() string {
	if c == nil || c.native == nil {
		return ""
	}
	return cStringToGo(c.native.version())
}

// ModuleDir returns the directory containing the loaded libcolorocket shared library.
func (c *Colorocket) ModuleDir() (string, error) {
	if c == nil || c.native == nil {
		return "", &Error{Code: CodeRun, Message: "library is closed"}
	}
	buf := make([]byte, 4096)
	rc := c.native.moduleDir(&buf[0], int32(len(buf)))
	if rc != int32(CodeOK) {
		return "", c.native.errFromCode(rc)
	}
	return cFixedBytesToString(buf), nil
}

// LibPath returns the resolved filesystem path of the loaded shared library.
func (c *Colorocket) LibPath() string {
	if c == nil {
		return ""
	}
	return c.libPath
}

// Close releases the underlying dynamic library handle.
func (c *Colorocket) Close() error {
	if c == nil {
		return nil
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.closed {
		return nil
	}
	c.closed = true
	if c.native != nil && c.native.handle != 0 {
		err := closeLibrary(c.native.handle)
		c.native.handle = 0
		return err
	}
	return nil
}

// ---------------------------------------------------------------------------
// 1. Color Namespace (`colorocket_icc_*`)
// ---------------------------------------------------------------------------

// ColorAPI provides general ICC color management operations.
type ColorAPI struct {
	n *nativeLib
}

// ProbeProfile parses read-only metadata from an in-memory ICC profile.
func (a *ColorAPI) ProbeProfile(iccData []byte, backend IccBackend) (*ProfileInfo, error) {
	var raw cProfileInfo
	rc := a.n.iccProbe(byteSlicePtr(iccData), uintptr(len(iccData)), int32(backend), &raw)
	runtime.KeepAlive(iccData)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &ProfileInfo{
		Colorspace:  cFixedBytesToString(raw.colorspace[:]),
		DeviceClass: cFixedBytesToString(raw.deviceClass[:]),
		PCS:         cFixedBytesToString(raw.pcs[:]),
		Description: cFixedBytesToString(raw.description[:]),
		Channels:    raw.channels,
	}, nil
}

// IccTransformRgba transforms an RGBA8 image from srcICC (nil/empty = built-in sRGB) to dstICC,
// preserving the alpha channel byte-for-byte.
func (a *ColorAPI) IccTransformRgba(
	srcICC, dstICC, rgba []byte,
	width, height uint32,
	intent IccIntent,
	bpc bool,
	backend IccBackend,
) ([]byte, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	outLen := int(width) * int(height) * 4
	out := make([]byte, outLen)
	rc := a.n.iccTransformRgba(
		byteSlicePtr(srcICC), uintptr(len(srcICC)),
		byteSlicePtr(dstICC), uintptr(len(dstICC)),
		byteSlicePtr(rgba),
		width, height,
		int32(intent), boolToInt32(bpc), int32(backend),
		&out[0], uintptr(len(out)),
	)
	runtime.KeepAlive(srcICC)
	runtime.KeepAlive(dstICC)
	runtime.KeepAlive(rgba)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// CmyToSrgbPreview reverse-transforms planar CMY device channels into sRGB RGB8 for visual preview.
// Falls back to `255 - CMY` ("1-CMY") when dstICC is nil/empty or lacks a reverse B2A table.
func (a *ColorAPI) CmyToSrgbPreview(
	dstICC, c, m, y []byte,
	width, height uint32,
	backend IccBackend,
) (*PreviewImage, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	rgbOut := make([]byte, int(width)*int(height)*3)
	methodBuf := make([]byte, 64)
	rc := a.n.iccCmyToSrgbPreview(
		byteSlicePtr(dstICC), uintptr(len(dstICC)),
		byteSlicePtr(c), byteSlicePtr(m), byteSlicePtr(y),
		width, height,
		int32(backend),
		&rgbOut[0], uintptr(len(rgbOut)),
		&methodBuf[0], uintptr(len(methodBuf)),
	)
	runtime.KeepAlive(dstICC)
	runtime.KeepAlive(c)
	runtime.KeepAlive(m)
	runtime.KeepAlive(y)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &PreviewImage{
		RGB:    rgbOut,
		Width:  width,
		Height: height,
		Method: cFixedBytesToString(methodBuf),
	}, nil
}

// ---------------------------------------------------------------------------
// 2. Image Namespace (`colorocket_img_*`)
// ---------------------------------------------------------------------------

// ImageAPI provides general print image processing, orientation, and canvas geometry primitives.
type ImageAPI struct {
	n *nativeLib
}

// RgbaToRgbWhite composites pixelCount RGBA8 pixels onto an opaque white background and returns RGB8 bytes.
func (a *ImageAPI) RgbaToRgbWhite(rgba []byte, pixelCount int) ([]byte, error) {
	if pixelCount <= 0 {
		return nil, &Error{Code: CodeArg, Message: "pixelCount must be positive"}
	}
	out := make([]byte, pixelCount*3)
	rc := a.n.imgRgbaToRgbWhite(byteSlicePtr(rgba), uintptr(pixelCount), &out[0], uintptr(len(out)))
	runtime.KeepAlive(rgba)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// RgbToCmykPlanes separates an RGB8 image into four 8-bit CMYK planes.
func (a *ImageAPI) RgbToCmykPlanes(rgb []byte, width, height uint32) (*CmykPlanes, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	planeSize := int(width) * int(height)
	c := make([]byte, planeSize)
	m := make([]byte, planeSize)
	y := make([]byte, planeSize)
	k := make([]byte, planeSize)
	rc := a.n.imgRgbToCmykPlanes(
		byteSlicePtr(rgb), width, height,
		&c[0], &m[0], &y[0], &k[0], uintptr(planeSize),
	)
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &CmykPlanes{C: c, M: m, Y: y, K: k, Width: width, Height: height}, nil
}

// RgbToCmyPlanes separates an RGB8 image into three 8-bit CMY planes.
func (a *ImageAPI) RgbToCmyPlanes(rgb []byte, width, height uint32) (*CmyPlanes, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	planeSize := int(width) * int(height)
	c := make([]byte, planeSize)
	m := make([]byte, planeSize)
	y := make([]byte, planeSize)
	rc := a.n.imgRgbToCmyPlanes(
		byteSlicePtr(rgb), width, height,
		&c[0], &m[0], &y[0], uintptr(planeSize),
	)
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &CmyPlanes{C: c, M: m, Y: y, Width: width, Height: height}, nil
}

// RgbToMonoDarkness converts an RGB8 image into an 8-bit monochrome darkness plane (`255 - Rec.601 luma`).
func (a *ImageAPI) RgbToMonoDarkness(rgb []byte, width, height uint32) ([]byte, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	out := make([]byte, int(width)*int(height))
	rc := a.n.imgRgbToMonoDarkness(byteSlicePtr(rgb), width, height, &out[0], uintptr(len(out)))
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// VerticalLineBeautify thickens isolated 1-pixel vertical opaque black lines in an RGBA8 buffer.
func (a *ImageAPI) VerticalLineBeautify(rgba []byte, width, height uint32) ([]byte, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	out := make([]byte, int(width)*int(height)*4)
	rc := a.n.imgVerticalLineBeautify(byteSlicePtr(rgba), width, height, &out[0], uintptr(len(out)))
	runtime.KeepAlive(rgba)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// ComputeCanvasGeometry computes N-up and borderless/bordered print canvas geometry.
func (a *ImageAPI) ComputeCanvasGeometry(req CanvasGeometryRequest) (*CanvasGeometry, error) {
	cReq := cCanvasGeometryRequest{
		paperWidthMM:  req.PaperWidthMM,
		paperHeightMM: req.PaperHeightMM,
		dpiX:          req.DpiX,
		dpiY:          req.DpiY,
		borderless:    boolToInt32(req.Borderless),
		nup:           req.Nup,
		srcWidth:      req.SrcWidth,
		srcHeight:     req.SrcHeight,
		roundPageDims: boolToInt32(req.RoundPageDims),
	}
	var cOut cCanvasGeometry
	rc := a.n.imgCanvasGeometry(&cReq, &cOut)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	count := int(cOut.slotCount)
	if count > MaxNupSlots {
		count = MaxNupSlots
	}
	slots := make([]CanvasRect, count)
	for i := 0; i < count; i++ {
		r := cOut.slotRects[i]
		slots[i] = CanvasRect{X: r.x, Y: r.y, Width: r.width, Height: r.height}
	}
	return &CanvasGeometry{
		PageWidthPx:    cOut.pageWidthPx,
		PageHeightPx:   cOut.pageHeightPx,
		AlignedWidthPx: cOut.alignedWidthPx,
		CanvasWidthPx:  cOut.canvasWidthPx,
		CanvasHeightPx: cOut.canvasHeightPx,
		NupCols:        cOut.nupCols,
		NupRows:        cOut.nupRows,
		NupSlots:       cOut.nupSlots,
		PrintableRect: CanvasRect{
			X:      cOut.printableRect.x,
			Y:      cOut.printableRect.y,
			Width:  cOut.printableRect.width,
			Height: cOut.printableRect.height,
		},
		SlotRects:    slots,
		RotateSource: cOut.rotateSource != 0,
	}, nil
}

// ExifOrientation extracts EXIF orientation (1..8) from encoded image bytes (JPEG/TIFF/PNG).
func (a *ImageAPI) ExifOrientation(data []byte) (int32, error) {
	if len(data) == 0 {
		return 1, &Error{Code: CodeArg, Message: "data is empty"}
	}
	var orientation int32
	rc := a.n.imgExifOrientation(&data[0], uintptr(len(data)), &orientation)
	runtime.KeepAlive(data)
	if rc != int32(CodeOK) {
		return 1, a.n.errFromCode(rc)
	}
	return orientation, nil
}

// ApplyOrientation rotates/flips tightly packed RGB8 pixels according to an EXIF orientation (1..8).
func (a *ImageAPI) ApplyOrientation(rgb []byte, width, height, orientation int32) (*RgbImage, error) {
	if len(rgb) == 0 || width <= 0 || height <= 0 {
		return nil, &Error{Code: CodeArg, Message: "invalid rgb input or dimensions"}
	}
	out := make([]byte, int(width)*int(height)*3)
	var ow, oh int32
	rc := a.n.imgApplyOrientation(&rgb[0], width, height, orientation, &out[0], uintptr(len(out)), &ow, &oh)
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &RgbImage{Data: out, Width: ow, Height: oh}, nil
}

// ---------------------------------------------------------------------------
// 3. Halftone Namespace (`colorocket_halftone_*`)
// ---------------------------------------------------------------------------

// HalftoneAPI provides dithering and MSB-first 1-bit plane packing/unpacking.
type HalftoneAPI struct {
	n *nativeLib
}

// Dither dithers a full raster image using the selected algorithm.
func (a *HalftoneAPI) Dither(
	algo DitherAlgorithm,
	buf []byte,
	width, height uint32,
	channels, threshold uint8,
) ([]byte, error) {
	if width == 0 || height == 0 || channels == 0 {
		return nil, &Error{Code: CodeArg, Message: "width, height, and channels must be positive"}
	}
	out := make([]byte, int(width)*int(height)*int(channels))
	rc := a.n.halftoneDither(
		int32(algo), byteSlicePtr(buf),
		width, height, channels, threshold,
		&out[0], uintptr(len(out)),
	)
	runtime.KeepAlive(buf)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// DitherStrip performs streaming strip-based dithering.
// When hasNextRow is true, buf and the returned slice hold `(rows + 1) * width * channels` bytes.
// carryErrRow is optional (may be nil) and is updated in-place when provided.
func (a *HalftoneAPI) DitherStrip(
	algo DitherAlgorithm,
	buf []byte,
	width, rows uint32,
	hasNextRow bool,
	channels, threshold uint8,
	rowOffset uint32,
	carryErrRow []int32,
) ([]byte, error) {
	if width == 0 || rows == 0 || channels == 0 {
		return nil, &Error{Code: CodeArg, Message: "width, rows, and channels must be positive"}
	}
	totalRows := int(rows)
	if hasNextRow {
		totalRows++
	}
	out := make([]byte, totalRows*int(width)*int(channels))
	rc := a.n.halftoneDitherStrip(
		int32(algo), byteSlicePtr(buf),
		width, rows, boolToInt32(hasNextRow),
		channels, threshold, rowOffset,
		int32SlicePtr(carryErrRow), uintptr(len(carryErrRow)),
		&out[0], uintptr(len(out)),
	)
	runtime.KeepAlive(buf)
	runtime.KeepAlive(carryErrRow)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// PackBitsMsb packs an 8-bit grayscale channel into an MSB-first 1-bit PackedBitPlane.
func (a *HalftoneAPI) PackBitsMsb(channel []byte, width, rows uint32, threshold uint8) (*PackedBitPlane, error) {
	if width == 0 || rows == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and rows must be positive"}
	}
	var raw cPackedBitPlane
	rc := a.n.halftonePackBitsMsb(byteSlicePtr(channel), width, rows, threshold, &raw)
	runtime.KeepAlive(channel)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	bits := a.n.copyAndFreeBuffer(&raw.packedBits)
	return &PackedBitPlane{
		PackedBits:   bits,
		AlignedWidth: raw.alignedWidth,
		Stride:       raw.stride,
		Rows:         raw.rows,
		DotCount:     raw.dotCount,
	}, nil
}

// UnpackBitsMsb unpacks an MSB-first 1-bit PackedBitPlane back into an 8-bit (0/255) channel.
func (a *HalftoneAPI) UnpackBitsMsb(plane *PackedBitPlane, width uint32) ([]byte, error) {
	if plane == nil || width == 0 || plane.Rows == 0 {
		return nil, &Error{Code: CodeArg, Message: "invalid packed bit plane or width"}
	}
	raw := cPackedBitPlane{
		packedBits: cBuffer{
			data: byteSlicePtr(plane.PackedBits),
			len:  uintptr(len(plane.PackedBits)),
		},
		alignedWidth: plane.AlignedWidth,
		stride:       plane.Stride,
		rows:         plane.Rows,
		dotCount:     plane.DotCount,
	}
	out := make([]byte, int(width)*int(plane.Rows))
	rc := a.n.halftoneUnpackBitsMsb(&raw, width, &out[0], uintptr(len(out)))
	runtime.KeepAlive(plane.PackedBits)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// ---------------------------------------------------------------------------
// 4. Codec Namespace (`colorocket_codec_*`)
// ---------------------------------------------------------------------------

// CodecAPI provides ITU-T T.82 (JBIG-1) and LZO1X compression/decompression codecs.
type CodecAPI struct {
	n *nativeLib
}

// T82EncodeBand encodes a 1-bit MSB-packed band into an ITU-T T.82 (JBIG-1) raw band payload.
func (a *CodecAPI) T82EncodeBand(packedBits []byte, alignedWidth, rows uint32, options T82Options) ([]byte, error) {
	var buf cBuffer
	rc := a.n.codecT82EncodeBand(
		byteSlicePtr(packedBits), uintptr(len(packedBits)),
		alignedWidth, rows, uint32(options), &buf,
	)
	runtime.KeepAlive(packedBits)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

// T82DecodeBand decodes an ITU-T T.82 (JBIG-1) raw band payload back into a 1-bit MSB-packed buffer.
func (a *CodecAPI) T82DecodeBand(jbigPayload []byte, alignedWidth, rows uint32, options T82Options) ([]byte, error) {
	if alignedWidth == 0 || rows == 0 {
		return nil, &Error{Code: CodeArg, Message: "alignedWidth and rows must be positive"}
	}
	stride := (int(alignedWidth) + 7) / 8
	out := make([]byte, stride*int(rows))
	rc := a.n.codecT82DecodeBand(
		byteSlicePtr(jbigPayload), uintptr(len(jbigPayload)),
		alignedWidth, rows, uint32(options),
		&out[0], uintptr(len(out)),
	)
	runtime.KeepAlive(jbigPayload)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// Lzo1xCompress compresses an arbitrary byte slice with LZO1X.
func (a *CodecAPI) Lzo1xCompress(input []byte) ([]byte, error) {
	var buf cBuffer
	rc := a.n.codecLzo1xCompress(byteSlicePtr(input), uintptr(len(input)), &buf)
	runtime.KeepAlive(input)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

// Lzo1xDecompress decompresses an LZO1X-compressed stream into a buffer of expectedLen bytes.
func (a *CodecAPI) Lzo1xDecompress(input []byte, expectedLen int) ([]byte, error) {
	if expectedLen < 0 {
		return nil, &Error{Code: CodeArg, Message: "expectedLen must be non-negative"}
	}
	out := make([]byte, expectedLen)
	rc := a.n.codecLzo1xDecompress(
		byteSlicePtr(input), uintptr(len(input)),
		uintptr(expectedLen),
		byteSlicePtr(out), uintptr(len(out)),
	)
	runtime.KeepAlive(input)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return out, nil
}

// ---------------------------------------------------------------------------
// 5. Sublimation Namespace (`colorocket_sublim_*`)
// ---------------------------------------------------------------------------

// SublimationAPI provides dye-sublimation ribbon plane encoders (Y/M/C/K/O/S/W).
type SublimationAPI struct {
	n *nativeLib
}

// EncodeYmc encodes an opaque RGBA8 image into column-major dye-sublimation Y, M, and C planes.
func (a *SublimationAPI) EncodeYmc(rgba []byte, width, height uint32) (*YmcPlanes, error) {
	if width == 0 || height == 0 {
		return nil, &Error{Code: CodeArg, Message: "width and height must be positive"}
	}
	planeSize := int(width) * int(height)
	y := make([]byte, planeSize)
	m := make([]byte, planeSize)
	c := make([]byte, planeSize)
	rc := a.n.sublimEncodeYmc(
		byteSlicePtr(rgba), width, height,
		&y[0], &m[0], &c[0], uintptr(planeSize),
	)
	runtime.KeepAlive(rgba)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return &YmcPlanes{Y: y, M: m, C: c, Width: width, Height: height}, nil
}

// EncodeKPlane encodes an 8-bit grayscale mask into a column-major LZO1X-compressed sublimation K plane.
func (a *SublimationAPI) EncodeKPlane(gray []byte, width, height uint32) ([]byte, error) {
	var buf cBuffer
	rc := a.n.sublimEncodeKPlane(byteSlicePtr(gray), width, height, &buf)
	runtime.KeepAlive(gray)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

func (s RibbonPlaneSpec) toC() cRibbonPlaneSpec {
	return cRibbonPlaneSpec{
		printSide:  s.PrintSide,
		width:      s.Width,
		height:     s.Height,
		ribbonType: s.RibbonType,
		printMode:  s.PrintMode,
		halfOffset: s.HalfOffset,
	}
}

// EncodeOPlane encodes a solid overcoat (O) ribbon plane.
func (a *SublimationAPI) EncodeOPlane(spec RibbonPlaneSpec) ([]byte, error) {
	cSpec := spec.toC()
	var buf cBuffer
	rc := a.n.sublimEncodeOPlane(&cSpec, &buf)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

// EncodeSPlane encodes a silver (S) ribbon plane from an 8-bit grayscale mask.
func (a *SublimationAPI) EncodeSPlane(gray []byte, spec RibbonPlaneSpec) ([]byte, error) {
	cSpec := spec.toC()
	var buf cBuffer
	rc := a.n.sublimEncodeSPlane(byteSlicePtr(gray), uintptr(len(gray)), &cSpec, &buf)
	runtime.KeepAlive(gray)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

// EncodeWPlane encodes a white (W) ribbon plane from an 8-bit grayscale mask.
func (a *SublimationAPI) EncodeWPlane(gray []byte, spec RibbonPlaneSpec) ([]byte, error) {
	cSpec := spec.toC()
	var buf cBuffer
	rc := a.n.sublimEncodeWPlane(byteSlicePtr(gray), uintptr(len(gray)), &cSpec, &buf)
	runtime.KeepAlive(gray)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	return a.n.copyAndFreeBuffer(&buf), nil
}

// ---------------------------------------------------------------------------
// 6. Thermal Namespace (`colorocket_thermal_*`)
// ---------------------------------------------------------------------------

// ThermalAPI provides the isolated proprietary thermal rgb2cmy pipeline.
type ThermalAPI struct {
	n *nativeLib
}

// DefaultOptions queries colorocket_thermal_options_init_ex() and returns a Go ThermalOptions struct.
func (a *ThermalAPI) DefaultOptions() ThermalOptions {
	var raw cThermalOptions
	a.n.thermalOptionsInitEx(&raw, unsafe.Sizeof(raw))
	o := ThermalOptions{
		FrameWidth:             raw.frameWidth,
		FrameHeight:            raw.frameHeight,
		FitEnabled:             raw.fitEnabled != 0,
		FitBasis:               FitBasis(raw.fitBasis),
		RotateLandscape:        raw.rotateLandscape != 0,
		PaperRGB:               raw.paperRGB,
		SharpenEnabled:         raw.sharpenEnabled != 0,
		SharpenRadius:          raw.sharpenRadius,
		SharpenThreshold:       raw.sharpenThreshold,
		SharpenAmount:          raw.sharpenAmount,
		SharpenSigma:           raw.sharpenSigma,
		SrcProfile:             cStringToGo(raw.srcProfile),
		DstProfile:             cStringToGo(raw.dstProfile),
		Intent:                 IccIntent(raw.intent),
		BlackPointCompensation: raw.blackPointCompensation != 0,
		NoPrecalc:              raw.noPrecalc != 0,
		BlackMode:              BlackMode(raw.blackMode),
		BlackWeight:            raw.blackWeight,
		LutEnabled:             raw.lutEnabled != 0,
		ChannelOrder:           raw.channelOrder,
		LutFile:                cStringToGo(raw.lutFile),
	}
	for i := 0; i < 3; i++ {
		t := raw.thermal[i]
		o.Thermal[i] = ThermalChannelConfig{
			Enabled:   t.enabled != 0,
			Mode:      ThermalMode(t.mode),
			Weight:    t.weight,
			KeepRatio: t.keepRatio,
			Up3:       t.up3,
			Up2:       t.up2,
			Up2s:      t.up2s,
			Up1:       t.up1,
			Up1s:      t.up1s,
			Cur:       t.cur,
			Dn:        t.dn,
		}
	}
	return o
}

func (a *ThermalAPI) buildCOptions(o *ThermalOptions) (cThermalOptions, [][]byte) {
	var raw cThermalOptions
	a.n.thermalOptionsInitEx(&raw, unsafe.Sizeof(raw))

	var pinned [][]byte
	pinStr := func(s string) *byte {
		if s == "" {
			return nil
		}
		b := cStrBytes(s)
		pinned = append(pinned, b)
		return &b[0]
	}

	raw.frameWidth = o.FrameWidth
	raw.frameHeight = o.FrameHeight
	raw.fitEnabled = boolToInt32(o.FitEnabled)
	raw.fitBasis = int32(o.FitBasis)
	raw.rotateLandscape = boolToInt32(o.RotateLandscape)
	raw.paperRGB = o.PaperRGB

	raw.sharpenEnabled = boolToInt32(o.SharpenEnabled)
	raw.sharpenRadius = o.SharpenRadius
	raw.sharpenThreshold = o.SharpenThreshold
	raw.sharpenAmount = o.SharpenAmount
	raw.sharpenSigma = o.SharpenSigma

	raw.srcProfile = pinStr(o.SrcProfile)
	raw.dstProfile = pinStr(o.DstProfile)
	raw.intent = int32(o.Intent)
	raw.blackPointCompensation = boolToInt32(o.BlackPointCompensation)
	raw.noPrecalc = boolToInt32(o.NoPrecalc)
	raw.blackMode = int32(o.BlackMode)
	raw.blackWeight = o.BlackWeight

	raw.lutEnabled = boolToInt32(o.LutEnabled)
	raw.channelOrder = o.ChannelOrder
	raw.lutFile = pinStr(o.LutFile)

	for i := 0; i < 3; i++ {
		t := o.Thermal[i]
		raw.thermal[i] = cThermal{
			enabled:   boolToInt32(t.Enabled),
			mode:      int32(t.Mode),
			weight:    t.Weight,
			keepRatio: t.KeepRatio,
			up3:       t.Up3,
			up2:       t.Up2,
			up2s:      t.Up2s,
			up1:       t.Up1,
			up1s:      t.Up1s,
			cur:       t.Cur,
			dn:        t.Dn,
		}
	}
	return raw, pinned
}

// NewEngine creates a ThermalEngine using optional in-memory ICC profiles and optional ICC backend.
// If backend is omitted, BackendDefault is used.
func (a *ThermalAPI) NewEngine(opts ThermalOptions, srcICC, dstICC []byte, backend ...IccBackend) (*ThermalEngine, error) {
	b := BackendDefault
	if len(backend) > 0 {
		b = backend[0]
	}
	raw, pinned := a.buildCOptions(&opts)
	var handle uintptr
	rc := a.n.thermalCreateWithBackend(
		&raw,
		byteSlicePtr(srcICC), uintptr(len(srcICC)),
		byteSlicePtr(dstICC), uintptr(len(dstICC)),
		int32(b),
		&handle,
	)
	runtime.KeepAlive(pinned)
	runtime.KeepAlive(srcICC)
	runtime.KeepAlive(dstICC)
	if rc != int32(CodeOK) || handle == 0 {
		return nil, a.n.errFromCode(rc)
	}
	eng := &ThermalEngine{n: a.n, handle: handle}
	runtime.SetFinalizer(eng, (*ThermalEngine).Close)
	return eng, nil
}

// Convert performs a one-shot thermal conversion (creates a temporary engine, runs, and destroys it).
func (a *ThermalAPI) Convert(opts ThermalOptions, rgb []byte, width, height int32) (*ThermalResult, error) {
	if len(rgb) == 0 || width <= 0 || height <= 0 {
		return nil, &Error{Code: CodeArg, Message: "invalid rgb input or dimensions"}
	}
	raw, pinned := a.buildCOptions(&opts)
	pixels := int(width) * int(height)
	if opts.FitEnabled && opts.FrameWidth > 0 && opts.FrameHeight > 0 {
		framePixels := int(opts.FrameWidth) * int(opts.FrameHeight)
		if framePixels > pixels {
			pixels = framePixels
		}
	}
	out := make([]byte, pixels*3)
	var ow, oh int32
	rc := a.n.thermalConvert(&raw, &rgb[0], width, height, &out[0], uintptr(len(out)), &ow, &oh)
	runtime.KeepAlive(pinned)
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, a.n.errFromCode(rc)
	}
	needed := int(ow) * int(oh) * 3
	if needed < len(out) {
		out = out[:needed]
	}
	return &ThermalResult{Planes: out, Width: ow, Height: oh}, nil
}

// ThermalEngine wraps an opaque native `colorocket_thermal_engine` handle.
type ThermalEngine struct {
	n      *nativeLib
	handle uintptr
}

// Close releases the underlying native thermal engine handle.
func (e *ThermalEngine) Close() {
	if e != nil && e.handle != 0 {
		e.n.thermalDestroy(e.handle)
		e.handle = 0
		runtime.SetFinalizer(e, nil)
	}
}

// Describe returns a human-readable UTF-8 summary of the thermal engine configuration.
func (e *ThermalEngine) Describe() string {
	if e == nil || e.handle == 0 {
		return ""
	}
	return cStringToGo(e.n.thermalDescribe(e.handle))
}

// Notes returns diagnostic notes from the most recent Run/RunEx call on the current OS thread.
func (e *ThermalEngine) Notes() string {
	if e == nil || e.handle == 0 {
		return ""
	}
	return cStringToGo(e.n.thermalNotes(e.handle))
}

// OutSize queries the output dimensions for an input image of size inW x inH.
func (e *ThermalEngine) OutSize(inW, inH int32) (int32, int32, error) {
	if e == nil || e.handle == 0 {
		return 0, 0, &Error{Code: CodeRun, Message: "thermal engine is closed"}
	}
	var ow, oh int32
	rc := e.n.thermalOutSize(e.handle, inW, inH, &ow, &oh)
	if rc != int32(CodeOK) {
		return 0, 0, e.n.errFromCode(rc)
	}
	return ow, oh, nil
}

// Run converts a tightly packed RGB8 image into three planar CMY/YMC buffers.
func (e *ThermalEngine) Run(rgb []byte, width, height int32) (*ThermalResult, error) {
	if e == nil || e.handle == 0 {
		return nil, &Error{Code: CodeRun, Message: "thermal engine is closed"}
	}
	if len(rgb) == 0 {
		return nil, &Error{Code: CodeArg, Message: "rgb buffer is empty"}
	}
	ow, oh, err := e.OutSize(width, height)
	if err != nil {
		return nil, err
	}
	out := make([]byte, int(ow)*int(oh)*3)
	var actualW, actualH int32
	rc := e.n.thermalRun(e.handle, &rgb[0], width, height, &out[0], uintptr(len(out)), &actualW, &actualH)
	runtime.KeepAlive(rgb)
	if rc != int32(CodeOK) {
		return nil, e.n.errFromCode(rc)
	}
	return &ThermalResult{Planes: out, Width: actualW, Height: actualH}, nil
}

// RunEx converts RGB8/RGBA8/BGRA8/RGBX8 pixels with an explicit row stride.
func (e *ThermalEngine) RunEx(pixels []byte, width, height int32, stride int, format PixelFormat) (*ThermalResult, error) {
	if e == nil || e.handle == 0 {
		return nil, &Error{Code: CodeRun, Message: "thermal engine is closed"}
	}
	if len(pixels) == 0 {
		return nil, &Error{Code: CodeArg, Message: "pixels buffer is empty"}
	}
	ow, oh, err := e.OutSize(width, height)
	if err != nil {
		return nil, err
	}
	out := make([]byte, int(ow)*int(oh)*3)
	var actualW, actualH int32
	rc := e.n.thermalRunEx(
		e.handle, &pixels[0], width, height,
		uintptr(stride), int32(format),
		&out[0], uintptr(len(out)),
		&actualW, &actualH,
	)
	runtime.KeepAlive(pixels)
	if rc != int32(CodeOK) {
		return nil, e.n.errFromCode(rc)
	}
	return &ThermalResult{Planes: out, Width: actualW, Height: actualH}, nil
}

// Preview reverse-transforms thermal engine output planes (in the engine's channel_order)
// back into interleaved sRGB RGB8 for visual preview.
func (e *ThermalEngine) Preview(planes []byte, width, height int32) (*PreviewImage, error) {
	if e == nil || e.handle == 0 {
		return nil, &Error{Code: CodeRun, Message: "thermal engine is closed"}
	}
	if len(planes) == 0 || width <= 0 || height <= 0 {
		return nil, &Error{Code: CodeArg, Message: "invalid planes input or dimensions"}
	}
	rgbOut := make([]byte, int(width)*int(height)*3)
	methodBuf := make([]byte, 64)
	rc := e.n.thermalPreview(
		e.handle, &planes[0], width, height,
		&rgbOut[0], uintptr(len(rgbOut)),
		&methodBuf[0], uintptr(len(methodBuf)),
	)
	runtime.KeepAlive(planes)
	if rc != int32(CodeOK) {
		return nil, e.n.errFromCode(rc)
	}
	return &PreviewImage{
		RGB:    rgbOut,
		Width:  uint32(width),
		Height: uint32(height),
		Method: cFixedBytesToString(methodBuf),
	}, nil
}
