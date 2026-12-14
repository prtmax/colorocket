package colorful

import "fmt"

// DefaultVersion is the default prebuilt libcolorful release version.
const DefaultVersion = "2.0.0"

// ABI constants mirroring colorful.h.
const (
	ABIVersion    = 2
	MaxNupSlots   = 64
)

// ErrorCode represents a status/error code returned by the native library (`COLORFUL_*`).
type ErrorCode int32

const (
	CodeOK     ErrorCode = 0 // COLORFUL_OK
	CodeArg    ErrorCode = 1 // COLORFUL_E_ARG
	CodeBuffer ErrorCode = 2 // COLORFUL_E_BUFFER
	CodeConfig ErrorCode = 3 // COLORFUL_E_CONFIG
	CodeRun    ErrorCode = 4 // COLORFUL_E_RUN
	CodeIO     ErrorCode = 5 // COLORFUL_E_IO
	CodeCodec  ErrorCode = 6 // COLORFUL_E_CODEC
)

// Error represents a non-zero return code from the native library.
type Error struct {
	Code    ErrorCode
	Message string
}

func (e *Error) Error() string {
	return fmt.Sprintf("colorful error %d: %s", e.Code, e.Message)
}

// PixelFormat selects the layout of input pixels (`COLORFUL_PIXEL_*`).
type PixelFormat int32

const (
	PixelRGB8  PixelFormat = 0 // COLORFUL_PIXEL_RGB8
	PixelRGBA8 PixelFormat = 1 // COLORFUL_PIXEL_RGBA8
	PixelBGRA8 PixelFormat = 2 // COLORFUL_PIXEL_BGRA8
	PixelRGBX8 PixelFormat = 3 // COLORFUL_PIXEL_RGBX8
)

// IccBackend selects the ICC engine backend at runtime (`COLORFUL_BACKEND_*`).
type IccBackend int32

const (
	BackendDefault IccBackend = 0 // COLORFUL_BACKEND_DEFAULT
	BackendMoxcms  IccBackend = 1 // COLORFUL_BACKEND_MOXCMS
	BackendLcms2   IccBackend = 2 // COLORFUL_BACKEND_LCMS2
)

// IccIntent selects the ICC rendering intent (`COLORFUL_INTENT_*`).
type IccIntent int32

const (
	IntentPerceptual           IccIntent = 0 // COLORFUL_INTENT_PERCEPTUAL
	IntentRelativeColorimetric IccIntent = 1 // COLORFUL_INTENT_RELATIVE_COLORIMETRIC
	IntentSaturation           IccIntent = 2 // COLORFUL_INTENT_SATURATION
	IntentAbsoluteColorimetric IccIntent = 3 // COLORFUL_INTENT_ABSOLUTE_COLORIMETRIC
)

// BlackMode controls K-channel handling for CMYK destination profiles (`COLORFUL_BLACK_*`).
type BlackMode int32

const (
	BlackFold BlackMode = 0 // COLORFUL_BLACK_FOLD
	BlackDrop BlackMode = 1 // COLORFUL_BLACK_DROP
)

// FitBasis selects the scaling basis axis (`COLORFUL_FIT_BASIS_*`).
type FitBasis int32

const (
	FitBasisHeight FitBasis = 0 // COLORFUL_FIT_BASIS_HEIGHT
	FitBasisWidth  FitBasis = 1 // COLORFUL_FIT_BASIS_WIDTH
)

// ThermalMode selects the thermal history subtraction mode (`COLORFUL_THERMAL_*`).
type ThermalMode int32

const (
	ThermalAdditive ThermalMode = 0 // COLORFUL_THERMAL_ADDITIVE
	ThermalRelative ThermalMode = 1 // COLORFUL_THERMAL_RELATIVE
)

// DitherAlgorithm selects a halftoning/dithering algorithm (`COLORFUL_DITHER_*`).
type DitherAlgorithm int32

const (
	DitherThreshold           DitherAlgorithm = 0 // COLORFUL_DITHER_THRESHOLD
	DitherFloydSteinberg      DitherAlgorithm = 1 // COLORFUL_DITHER_FLOYD_STEINBERG
	DitherVendorRgbLut        DitherAlgorithm = 2 // COLORFUL_DITHER_VENDOR_RGB_LUT
	DitherVendorMonoSerpentine DitherAlgorithm = 3 // COLORFUL_DITHER_VENDOR_MONO_SERPENTINE
	DitherBayer8x8Inkjet      DitherAlgorithm = 4 // COLORFUL_DITHER_BAYER8X8_INKJET
	DitherBayer8x8Sublimation DitherAlgorithm = 5 // COLORFUL_DITHER_BAYER8X8_SUBLIMATION
	DitherTextLineEnhance     DitherAlgorithm = 6 // COLORFUL_DITHER_TEXT_LINE_ENHANCE
)

// T82Options is a bitmask of ITU-T T.82 (JBIG-1) encoder/decoder option flags (`COLORFUL_T82_*`).
type T82Options uint32

const (
	T82Tpbon   T82Options = 0x08 // COLORFUL_T82_TPBON
	T82Lrltwo  T82Options = 0x40 // COLORFUL_T82_LRLTWO
	T82Default T82Options = 0x48 // COLORFUL_T82_DEFAULT (LRLTWO | TPBON)
)

// Config configures how colorful.Open resolves and loads libcolorful at runtime.
type Config struct {
	// Version is the release version to download if not using a local library (defaults to DefaultVersion).
	Version string
	// Variant is the ICC backend build variant: "moxcms" (default), "lcms2", or "dual".
	Variant string
	// Registry overrides COLORFUL_REGISTRY and DefaultRegistry.
	Registry string
	// CacheDir overrides COLORFUL_CACHE_DIR and the platform user cache directory.
	CacheDir string
	// LibPath loads a specific shared library file directly, bypassing registry lookup.
	LibPath string
}

// ProfileInfo holds metadata probed from an ICC profile header.
type ProfileInfo struct {
	Colorspace  string
	DeviceClass string
	PCS         string
	Description string
	Channels    uint32
}

// PreviewImage holds an interleaved sRGB RGB8 preview image and the method used to produce it.
type PreviewImage struct {
	RGB    []byte
	Width  uint32
	Height uint32
	Method string
}

// CmykPlanes holds separated 8-bit C, M, Y, and K channel planes.
type CmykPlanes struct {
	C      []byte
	M      []byte
	Y      []byte
	K      []byte
	Width  uint32
	Height uint32
}

// CmyPlanes holds separated 8-bit C, M, and Y channel planes.
type CmyPlanes struct {
	C      []byte
	M      []byte
	Y      []byte
	Width  uint32
	Height uint32
}

// YmcPlanes holds column-major dye-sublimation Y, M, and C planes.
type YmcPlanes struct {
	Y      []byte
	M      []byte
	C      []byte
	Width  uint32
	Height uint32
}

// RgbImage holds tightly packed 24-bit RGB8 pixel data with dimensions.
type RgbImage struct {
	Data   []byte
	Width  int32
	Height int32
}

// PackedBitPlane holds an MSB-first 1-bit packed plane result.
type PackedBitPlane struct {
	PackedBits   []byte
	AlignedWidth uint32
	Stride       uint32
	Rows         uint32
	DotCount     uint32
}

// CanvasRect represents an integer rectangle inside a raster canvas.
type CanvasRect struct {
	X      int32
	Y      int32
	Width  int32
	Height int32
}

// CanvasGeometryRequest specifies print media and N-up parameters for ComputeCanvasGeometry.
type CanvasGeometryRequest struct {
	PaperWidthMM  float64
	PaperHeightMM float64
	DpiX          int32
	DpiY          int32
	Borderless    bool
	Nup           int32
	SrcWidth      int32
	SrcHeight     int32
	RoundPageDims bool
}

// CanvasGeometry holds computed N-up and borderless/bordered print canvas geometry.
type CanvasGeometry struct {
	PageWidthPx    int32
	PageHeightPx   int32
	AlignedWidthPx int32
	CanvasWidthPx  int32
	CanvasHeightPx int32
	NupCols        int32
	NupRows        int32
	NupSlots       int32
	PrintableRect  CanvasRect
	SlotRects      []CanvasRect
	RotateSource   bool
}

// RibbonPlaneSpec specifies ribbon geometry and print mode for sublimation O/S/W plane encoders.
type RibbonPlaneSpec struct {
	PrintSide  int32
	Width      uint32
	Height     uint32
	RibbonType int32
	PrintMode  int32
	HalfOffset int32
}

// ThermalChannelConfig configures 7-tap thermal history compensation for one channel.
type ThermalChannelConfig struct {
	Enabled   bool
	Mode      ThermalMode
	Weight    float64
	KeepRatio float64
	Up3       float64
	Up2       float64
	Up2s      float64
	Up1       float64
	Up1s      float64
	Cur       float64
	Dn        float64
}

// ThermalOptions configures the proprietary thermal rgb2cmy engine.
type ThermalOptions struct {
	FrameWidth      int32
	FrameHeight     int32
	FitEnabled      bool
	FitBasis        FitBasis
	RotateLandscape bool
	PaperRGB        [3]uint8

	SharpenEnabled   bool
	SharpenRadius    int32
	SharpenThreshold int32
	SharpenAmount    float64
	SharpenSigma     float64

	SrcProfile             string
	DstProfile             string
	Intent                 IccIntent
	BlackPointCompensation bool
	NoPrecalc              bool
	BlackMode              BlackMode
	BlackWeight            [3]float64

	LutEnabled   bool
	ChannelOrder [3]int32
	LutFile      string

	Thermal [3]ThermalChannelConfig
}

// ThermalResult holds the 3-plane output of a thermal rgb2cmy conversion.
type ThermalResult struct {
	Planes []byte
	Width  int32
	Height int32
}

// Plane returns the i-th channel plane slice (0 <= i < 3) of length Width*Height.
func (r *ThermalResult) Plane(i int) []byte {
	if r == nil || i < 0 || i >= 3 {
		return nil
	}
	planeSize := int(r.Width) * int(r.Height)
	start := i * planeSize
	end := start + planeSize
	if start < 0 || end > len(r.Planes) {
		return nil
	}
	return r.Planes[start:end]
}
