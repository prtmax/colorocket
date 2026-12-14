//go:build js && wasm

// Package colorocket provides a syscall/js WebAssembly bridge over `colorocket_wasm.wasm`
// when targeting `GOOS=js GOARCH=wasm`.
package colorocket

import (
	"encoding/json"
	"fmt"
	"syscall/js"
)

// Colorocket is the root handle to a loaded `colorocket_wasm.wasm` JS module,
// exposing the same six isolated API namespaces as the native purego build.
type Colorocket struct {
	Color       *ColorAPI
	Image       *ImageAPI
	Halftone    *HalftoneAPI
	Codec       *CodecAPI
	Sublimation *SublimationAPI
	Thermal     *ThermalAPI

	mod js.Value
}

// Open attaches to the global `colorocket_wasm` JS module (`globalThis.colorocketWasm`
// or `globalThis.__colorocket_wasm`). For custom JS module bindings, use OpenWithWasmModule.
func Open(_ Config) (*Colorocket, error) {
	g := js.Global()
	for _, key := range []string{"colorocketWasm", "__colorocket_wasm", "colorocket"} {
		v := g.Get(key)
		if !v.IsUndefined() && !v.IsNull() {
			return OpenWithWasmModule(v)
		}
	}
	return nil, &Error{
		Code:    CodeConfig,
		Message: "colorocket_wasm module not found on globalThis (expected globalThis.colorocketWasm)",
	}
}

// OpenWithWasmModule wraps an already-initialized `colorocket_wasm.wasm` wasm-bindgen JS module.
func OpenWithWasmModule(mod js.Value) (*Colorocket, error) {
	if mod.IsUndefined() || mod.IsNull() {
		return nil, &Error{Code: CodeArg, Message: "wasm module must be non-null"}
	}
	c := &Colorocket{mod: mod}
	c.Color = &ColorAPI{mod: mod}
	c.Image = &ImageAPI{mod: mod}
	c.Halftone = &HalftoneAPI{mod: mod}
	c.Codec = &CodecAPI{mod: mod}
	c.Sublimation = &SublimationAPI{mod: mod}
	c.Thermal = &ThermalAPI{mod: mod}
	return c, nil
}

func (c *Colorocket) Version() string {
	if c == nil || c.mod.IsUndefined() || c.mod.IsNull() {
		return ""
	}
	return c.mod.Call("version").String()
}

func (c *Colorocket) ModuleDir() (string, error) {
	return "", &Error{Code: CodeRun, Message: "ModuleDir is not applicable on js/wasm"}
}

func (c *Colorocket) LibPath() string {
	return "colorocket_wasm.wasm"
}

func (c *Colorocket) Close() error {
	return nil
}

func bytesToJS(b []byte) js.Value {
	arr := js.Global().Get("Uint8Array").New(len(b))
	if len(b) > 0 {
		js.CopyBytesToJS(arr, b)
	}
	return arr
}

func jsToBytes(v js.Value) []byte {
	n := v.Get("byteLength").Int()
	if n == 0 {
		n = v.Length()
	}
	out := make([]byte, n)
	if n > 0 {
		js.CopyBytesToGo(out, v)
	}
	return out
}

func callWasm(mod js.Value, fn string, args ...any) (res js.Value, err error) {
	defer func() {
		if r := recover(); r != nil {
			err = &Error{Code: CodeRun, Message: fmt.Sprintf("colorocket_wasm.%s failed: %v", fn, r)}
		}
	}()
	return mod.Call(fn, args...), nil
}

// ---------------------------------------------------------------------------
// 1. Color Namespace
// ---------------------------------------------------------------------------

type ColorAPI struct {
	mod js.Value
}

func (a *ColorAPI) ProbeProfile(_ []byte, _ IccBackend) (*ProfileInfo, error) {
	return nil, &Error{Code: CodeRun, Message: "ProbeProfile is only available on native targets"}
}

func (a *ColorAPI) IccTransformRgba(
	srcICC, dstICC, rgbaIn []byte,
	width, height uint32,
	intent IccIntent,
	bpc bool,
	_ IccBackend,
) ([]byte, error) {
	v, err := callWasm(a.mod, "iccTransformRgba",
		bytesToJS(srcICC), bytesToJS(dstICC), bytesToJS(rgbaIn),
		width, height, int(intent), bpc)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *ColorAPI) CmyToSrgbPreview(
	dstICC, c, m, y []byte,
	width, height uint32,
	_ IccBackend,
) (*PreviewImage, error) {
	v, err := callWasm(a.mod, "iccCmyToSrgbPreview",
		bytesToJS(dstICC), bytesToJS(c), bytesToJS(m), bytesToJS(y), width, height)
	if err != nil {
		return nil, err
	}
	return &PreviewImage{
		RGB:    jsToBytes(v),
		Width:  width,
		Height: height,
		Method: "wasm-moxcms",
	}, nil
}

// ---------------------------------------------------------------------------
// 2. Image Namespace
// ---------------------------------------------------------------------------

type ImageAPI struct {
	mod js.Value
}

func (a *ImageAPI) RgbaToRgbWhite(rgba []byte, pixelCount int) ([]byte, error) {
	v, err := callWasm(a.mod, "rgbaToRgbWhite", bytesToJS(rgba), pixelCount)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *ImageAPI) RgbToCmykPlanes(rgb []byte, width, height uint32) (*CmykPlanes, error) {
	v, err := callWasm(a.mod, "rgbToCmykPlanes", bytesToJS(rgb), width, height)
	if err != nil {
		return nil, err
	}
	raw := jsToBytes(v)
	n := int(width) * int(height)
	if len(raw) < n*4 {
		return nil, &Error{Code: CodeBuffer, Message: "unexpected CMYK output length"}
	}
	return &CmykPlanes{
		C:      append([]byte(nil), raw[0:n]...),
		M:      append([]byte(nil), raw[n:2*n]...),
		Y:      append([]byte(nil), raw[2*n:3*n]...),
		K:      append([]byte(nil), raw[3*n:4*n]...),
		Width:  width,
		Height: height,
	}, nil
}

func (a *ImageAPI) RgbToCmyPlanes(rgb []byte, width, height uint32) (*CmyPlanes, error) {
	v, err := callWasm(a.mod, "rgbToCmyPlanes", bytesToJS(rgb), width, height)
	if err != nil {
		return nil, err
	}
	raw := jsToBytes(v)
	n := int(width) * int(height)
	if len(raw) < n*3 {
		return nil, &Error{Code: CodeBuffer, Message: "unexpected CMY output length"}
	}
	return &CmyPlanes{
		C:      append([]byte(nil), raw[0:n]...),
		M:      append([]byte(nil), raw[n:2*n]...),
		Y:      append([]byte(nil), raw[2*n:3*n]...),
		Width:  width,
		Height: height,
	}, nil
}

func (a *ImageAPI) RgbToMonoDarkness(rgb []byte, width, height uint32) ([]byte, error) {
	v, err := callWasm(a.mod, "rgbToMonoDarkness", bytesToJS(rgb), width, height)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *ImageAPI) VerticalLineBeautify(rgba []byte, width, height uint32) ([]byte, error) {
	v, err := callWasm(a.mod, "verticalLineBeautify", bytesToJS(rgba), width, height)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *ImageAPI) ComputeCanvasGeometry(req CanvasGeometryRequest) (*CanvasGeometry, error) {
	payload := map[string]any{
		"paper_width_mm":  req.PaperWidthMM,
		"paper_height_mm": req.PaperHeightMM,
		"dpi_x":           req.DpiX,
		"dpi_y":           req.DpiY,
		"borderless":      req.Borderless,
		"nup":             req.Nup,
		"round_page_dims": req.RoundPageDims,
	}
	if req.SrcWidth > 0 {
		payload["src_width"] = req.SrcWidth
	}
	if req.SrcHeight > 0 {
		payload["src_height"] = req.SrcHeight
	}
	reqBytes, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}
	v, err := callWasm(a.mod, "computeCanvasGeometry", string(reqBytes))
	if err != nil {
		return nil, err
	}
	var parsed struct {
		PageWidthPx    int32 `json:"page_width_px"`
		PageHeightPx   int32 `json:"page_height_px"`
		AlignedWidthPx int32 `json:"aligned_width_px"`
		CanvasWidthPx  int32 `json:"canvas_width_px"`
		CanvasHeightPx int32 `json:"canvas_height_px"`
		NupCols        int32 `json:"nup_cols"`
		NupRows        int32 `json:"nup_rows"`
		NupSlots       int32 `json:"nup_slots"`
		PrintableRect  struct {
			X      int32 `json:"x"`
			Y      int32 `json:"y"`
			Width  int32 `json:"width"`
			Height int32 `json:"height"`
		} `json:"printable_rect"`
		SlotRects []struct {
			X      int32 `json:"x"`
			Y      int32 `json:"y"`
			Width  int32 `json:"width"`
			Height int32 `json:"height"`
		} `json:"slot_rects"`
		RotateSource bool `json:"rotate_source"`
	}
	if err := json.Unmarshal([]byte(v.String()), &parsed); err != nil {
		return nil, err
	}
	slots := make([]CanvasRect, len(parsed.SlotRects))
	for i, s := range parsed.SlotRects {
		slots[i] = CanvasRect{X: s.X, Y: s.Y, Width: s.Width, Height: s.Height}
	}
	return &CanvasGeometry{
		PageWidthPx:    parsed.PageWidthPx,
		PageHeightPx:   parsed.PageHeightPx,
		AlignedWidthPx: parsed.AlignedWidthPx,
		CanvasWidthPx:  parsed.CanvasWidthPx,
		CanvasHeightPx: parsed.CanvasHeightPx,
		NupCols:        parsed.NupCols,
		NupRows:        parsed.NupRows,
		NupSlots:       parsed.NupSlots,
		PrintableRect: CanvasRect{
			X:      parsed.PrintableRect.X,
			Y:      parsed.PrintableRect.Y,
			Width:  parsed.PrintableRect.Width,
			Height: parsed.PrintableRect.Height,
		},
		SlotRects:    slots,
		RotateSource: parsed.RotateSource,
	}, nil
}

func (a *ImageAPI) ExifOrientation(_ []byte) (int32, error) {
	return 1, &Error{Code: CodeRun, Message: "ExifOrientation is only available on native targets"}
}

func (a *ImageAPI) ApplyOrientation(_ []byte, _, _, _ int32) (*RgbImage, error) {
	return nil, &Error{Code: CodeRun, Message: "ApplyOrientation is only available on native targets"}
}

// ---------------------------------------------------------------------------
// 3. Halftone Namespace
// ---------------------------------------------------------------------------

type HalftoneAPI struct {
	mod js.Value
}

func (a *HalftoneAPI) Dither(
	algo DitherAlgorithm,
	bufIn []byte,
	width, height uint32,
	channels, threshold uint8,
) ([]byte, error) {
	v, err := callWasm(a.mod, "dither", int(algo), bytesToJS(bufIn), width, height, channels, threshold)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *HalftoneAPI) DitherStrip(
	algo DitherAlgorithm,
	bufIn []byte,
	width, rows uint32,
	hasNextRow bool,
	channels, threshold uint8,
	rowOffset uint32,
	carryErrRow []int32,
) ([]byte, error) {
	jsCarry := js.Global().Get("Int32Array").New(len(carryErrRow))
	for i, val := range carryErrRow {
		jsCarry.SetIndex(i, val)
	}
	v, err := callWasm(a.mod, "ditherStrip",
		int(algo), bytesToJS(bufIn), width, rows, hasNextRow,
		channels, threshold, rowOffset, jsCarry)
	if err != nil {
		return nil, err
	}
	for i := range carryErrRow {
		carryErrRow[i] = int32(jsCarry.Index(i).Int())
	}
	return jsToBytes(v), nil
}

func (a *HalftoneAPI) PackBitsMsb(channel []byte, width, rows uint32, threshold uint8) (*PackedBitPlane, error) {
	v, err := callWasm(a.mod, "packBitsMsb", bytesToJS(channel), width, rows, threshold)
	if err != nil {
		return nil, err
	}
	plane := &PackedBitPlane{
		PackedBits:   jsToBytes(v.Get("packed_bits")),
		AlignedWidth: uint32(v.Get("aligned_width").Int()),
		Stride:       uint32(v.Get("stride").Int()),
		Rows:         uint32(v.Get("rows").Int()),
		DotCount:     uint32(v.Get("dot_count").Int()),
	}
	if freeFn := v.Get("free"); freeFn.Type() == js.TypeFunction {
		v.Call("free")
	}
	return plane, nil
}

func (a *HalftoneAPI) UnpackBitsMsb(plane *PackedBitPlane, width uint32) ([]byte, error) {
	if plane == nil {
		return nil, &Error{Code: CodeArg, Message: "plane is nil"}
	}
	v, err := callWasm(a.mod, "unpackBitsMsb",
		bytesToJS(plane.PackedBits), plane.AlignedWidth, plane.Stride, plane.Rows, width)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

// ---------------------------------------------------------------------------
// 4. Codec Namespace
// ---------------------------------------------------------------------------

type CodecAPI struct {
	mod js.Value
}

func (a *CodecAPI) T82EncodeBand(packedBits []byte, alignedWidth, rows uint32, options T82Options) ([]byte, error) {
	v, err := callWasm(a.mod, "t82EncodeBand", bytesToJS(packedBits), alignedWidth, rows, uint32(options))
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *CodecAPI) T82DecodeBand(jbigPayload []byte, alignedWidth, rows uint32, options T82Options) ([]byte, error) {
	v, err := callWasm(a.mod, "t82DecodeBand", bytesToJS(jbigPayload), alignedWidth, rows, uint32(options))
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *CodecAPI) Lzo1xCompress(input []byte) ([]byte, error) {
	v, err := callWasm(a.mod, "lzo1xCompress", bytesToJS(input))
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *CodecAPI) Lzo1xDecompress(input []byte, expectedLen int) ([]byte, error) {
	v, err := callWasm(a.mod, "lzo1xDecompress", bytesToJS(input), expectedLen)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

// ---------------------------------------------------------------------------
// 5. Sublimation Namespace
// ---------------------------------------------------------------------------

type SublimationAPI struct {
	mod js.Value
}

func (a *SublimationAPI) EncodeYmc(rgba []byte, width, height uint32) (*YmcPlanes, error) {
	v, err := callWasm(a.mod, "sublimationEncodeYmc", bytesToJS(rgba), width, height)
	if err != nil {
		return nil, err
	}
	raw := jsToBytes(v)
	n := int(width) * int(height)
	if len(raw) < n*3 {
		return nil, &Error{Code: CodeBuffer, Message: "unexpected YMC output length"}
	}
	return &YmcPlanes{
		Y:      append([]byte(nil), raw[0:n]...),
		M:      append([]byte(nil), raw[n:2*n]...),
		C:      append([]byte(nil), raw[2*n:3*n]...),
		Width:  width,
		Height: height,
	}, nil
}

func (a *SublimationAPI) EncodeKPlane(gray []byte, width, height uint32) ([]byte, error) {
	v, err := callWasm(a.mod, "sublimationEncodeKPlane", bytesToJS(gray), width, height)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *SublimationAPI) EncodeOPlane(spec RibbonPlaneSpec) ([]byte, error) {
	v, err := callWasm(a.mod, "sublimationEncodeOPlane",
		spec.PrintSide, spec.Width, spec.Height, spec.RibbonType, spec.PrintMode, spec.HalfOffset)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *SublimationAPI) EncodeSPlane(gray []byte, spec RibbonPlaneSpec) ([]byte, error) {
	v, err := callWasm(a.mod, "sublimationEncodeSPlane",
		bytesToJS(gray), spec.PrintSide, spec.Width, spec.Height, spec.RibbonType, spec.PrintMode, spec.HalfOffset)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

func (a *SublimationAPI) EncodeWPlane(gray []byte, spec RibbonPlaneSpec) ([]byte, error) {
	v, err := callWasm(a.mod, "sublimationEncodeWPlane",
		bytesToJS(gray), spec.PrintSide, spec.Width, spec.Height, spec.RibbonType, spec.PrintMode, spec.HalfOffset)
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}

// ---------------------------------------------------------------------------
// 6. Thermal Namespace
// ---------------------------------------------------------------------------

type ThermalAPI struct {
	mod js.Value
}

func (a *ThermalAPI) DefaultOptions() ThermalOptions {
	return ThermalOptions{}
}

func (a *ThermalAPI) Convert(opts ThermalOptions, dstICC, pixels []byte, width, height int32, stride int, format PixelFormat) ([]byte, error) {
	optMap := map[string]any{
		"fit_enabled":              opts.FitEnabled,
		"fit_basis":                int(opts.FitBasis),
		"rotate_landscape":         opts.RotateLandscape,
		"sharpen_enabled":          opts.SharpenEnabled,
		"intent":                   int(opts.Intent),
		"black_point_compensation": opts.BlackPointCompensation,
		"no_precalc":               opts.NoPrecalc,
		"black_mode":               int(opts.BlackMode),
		"lut_enabled":              opts.LutEnabled,
	}
	if opts.FrameWidth > 0 {
		optMap["frame_width"] = opts.FrameWidth
	}
	if opts.FrameHeight > 0 {
		optMap["frame_height"] = opts.FrameHeight
	}
	optJSON, err := json.Marshal(optMap)
	if err != nil {
		return nil, err
	}
	v, err := callWasm(a.mod, "thermalConvertRgba",
		bytesToJS(pixels), uint32(width), uint32(height), stride, int(format),
		bytesToJS(dstICC), string(optJSON))
	if err != nil {
		return nil, err
	}
	return jsToBytes(v), nil
}
