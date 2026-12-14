//go:build !wasm

package colorocket

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
)

func openTestLib(t *testing.T) *Colorocket {
	t.Helper()
	lib, err := Open(Config{})
	if err != nil {
		t.Fatalf("Open(Config{}) failed: %v", err)
	}
	t.Cleanup(func() {
		_ = lib.Close()
	})
	return lib
}

func findTestProfile(t *testing.T) (string, []byte) {
	t.Helper()
	candidates := []string{
		os.Getenv("COLOROCKET_TEST_PROFILE"),
		os.Getenv("COLOROCKET_TEST_ICC"),
	}
	for _, p := range candidates {
		if p == "" {
			continue
		}
		if data, err := os.ReadFile(p); err == nil && len(data) > 0 {
			return p, data
		}
	}
	t.Skip("ICC profile not set; set COLOROCKET_TEST_PROFILE to run ICC tests")
	return "", nil
}

func TestOpenVersionAndModuleDir(t *testing.T) {
	lib := openTestLib(t)
	v := lib.Version()
	if v == "" {
		t.Fatal("Version() returned empty string")
	}
	if !strings.HasPrefix(v, "2.") {
		t.Fatalf("expected v2.x version string, got %q", v)
	}
	dir, err := lib.ModuleDir()
	if err != nil {
		t.Fatalf("ModuleDir() failed: %v", err)
	}
	if dir == "" {
		t.Fatal("ModuleDir() returned empty string")
	}
	if lib.LibPath() == "" {
		t.Fatal("LibPath() returned empty string")
	}

	// Verify explicit Config{LibPath: ...} also works.
	lib2, err := Open(Config{LibPath: lib.LibPath()})
	if err != nil {
		t.Fatalf("Open(Config{LibPath}) failed: %v", err)
	}
	defer func() { _ = lib2.Close() }()
	if lib2.Version() != v {
		t.Fatalf("version mismatch: %q vs %q", lib2.Version(), v)
	}
}

func TestColorNamespace(t *testing.T) {
	lib := openTestLib(t)
	_, iccBytes := findTestProfile(t)

	// 1. ProbeProfile
	info, err := lib.Color.ProbeProfile(iccBytes, BackendDefault)
	if err != nil {
		t.Fatalf("ProbeProfile failed: %v", err)
	}
	if info.Channels == 0 || info.Colorspace == "" {
		t.Fatalf("unexpected ProfileInfo: %+v", info)
	}

	// 2. CmyToSrgbPreview with nil ICC (fallback 1-CMY)
	const w, h uint32 = 2, 2
	cPlane := []byte{0, 255, 100, 50}
	mPlane := []byte{0, 0, 150, 200}
	yPlane := []byte{0, 0, 50, 255}
	prevFallback, err := lib.Color.CmyToSrgbPreview(nil, cPlane, mPlane, yPlane, w, h, BackendDefault)
	if err != nil {
		t.Fatalf("CmyToSrgbPreview (fallback) failed: %v", err)
	}
	if prevFallback.Method != "1-CMY" {
		t.Fatalf("expected fallback method 1-CMY, got %q", prevFallback.Method)
	}
	if prevFallback.Width != w || prevFallback.Height != h || len(prevFallback.RGB) != int(w*h*3) {
		t.Fatalf("unexpected preview shape: %dx%d (%d bytes)", prevFallback.Width, prevFallback.Height, len(prevFallback.RGB))
	}
	// Pixel 0: CMY(0,0,0) -> RGB(255,255,255)
	if prevFallback.RGB[0] != 255 || prevFallback.RGB[1] != 255 || prevFallback.RGB[2] != 255 {
		t.Fatalf("unexpected pixel 0 RGB: %v", prevFallback.RGB[:3])
	}

	// 3. CmyToSrgbPreview with device ICC
	prevICC, err := lib.Color.CmyToSrgbPreview(iccBytes, cPlane, mPlane, yPlane, w, h, BackendDefault)
	if err != nil {
		t.Fatalf("CmyToSrgbPreview (ICC) failed: %v", err)
	}
	if len(prevICC.RGB) != int(w*h*3) || prevICC.Method == "" {
		t.Fatalf("unexpected ICC preview result: method=%q len=%d", prevICC.Method, len(prevICC.RGB))
	}

	// 4. IccTransformRgba (sRGB -> dstICC or dstICC proofing; verify alpha preservation)
	rgba := []byte{
		255, 0, 0, 128,
		0, 255, 0, 64,
		0, 0, 255, 200,
		120, 130, 140, 255,
	}
	// Note: cmy_device.icm is a CMY output profile; test IccTransformRgba with it
	// (if the profile is CMY output, transform_rgba may succeed or return Config error depending on profile class).
	transformed, err := lib.Color.IccTransformRgba(nil, iccBytes, rgba, w, h, IntentPerceptual, true, BackendDefault)
	if err == nil {
		if len(transformed) != len(rgba) {
			t.Fatalf("expected %d bytes, got %d", len(rgba), len(transformed))
		}
		for i := 0; i < int(w*h); i++ {
			if transformed[i*4+3] != rgba[i*4+3] {
				t.Fatalf("alpha not preserved at pixel %d: got %d want %d", i, transformed[i*4+3], rgba[i*4+3])
			}
		}
	} else {
		// Still verify error is a structured *Error
		if _, ok := err.(*Error); !ok {
			t.Fatalf("expected *Error, got %T: %v", err, err)
		}
	}
}

func TestImageNamespace(t *testing.T) {
	lib := openTestLib(t)

	// 1. RgbaToRgbWhite
	rgba := []byte{
		0, 0, 0, 0, // fully transparent -> white (255, 255, 255)
		100, 150, 200, 255, // fully opaque -> (100, 150, 200)
	}
	rgb, err := lib.Image.RgbaToRgbWhite(rgba, 2)
	if err != nil {
		t.Fatalf("RgbaToRgbWhite failed: %v", err)
	}
	wantRGB := []byte{255, 255, 255, 100, 150, 200}
	if !bytes.Equal(rgb, wantRGB) {
		t.Fatalf("RgbaToRgbWhite got %v, want %v", rgb, wantRGB)
	}

	// 2. RgbToCmykPlanes
	cmyk, err := lib.Image.RgbToCmykPlanes(rgb, 2, 1)
	if err != nil {
		t.Fatalf("RgbToCmykPlanes failed: %v", err)
	}
	if cmyk.Width != 2 || cmyk.Height != 1 || len(cmyk.C) != 2 || len(cmyk.K) != 2 {
		t.Fatalf("unexpected CmykPlanes: %+v", cmyk)
	}
	if cmyk.C[0] != 0 || cmyk.M[0] != 0 || cmyk.Y[0] != 0 || cmyk.K[0] != 0 {
		t.Fatalf("white pixel should have zero CMYK, got (%d,%d,%d,%d)", cmyk.C[0], cmyk.M[0], cmyk.Y[0], cmyk.K[0])
	}

	// 3. RgbToCmyPlanes
	cmy, err := lib.Image.RgbToCmyPlanes(rgb, 2, 1)
	if err != nil {
		t.Fatalf("RgbToCmyPlanes failed: %v", err)
	}
	if cmy.C[0] != 0 || cmy.M[0] != 0 || cmy.Y[0] != 0 {
		t.Fatalf("white pixel should have zero CMY, got (%d,%d,%d)", cmy.C[0], cmy.M[0], cmy.Y[0])
	}
	if cmy.C[1] == 0 || cmy.M[1] == 0 || cmy.Y[1] == 0 || !(cmy.C[1] > cmy.M[1] && cmy.M[1] > cmy.Y[1]) {
		t.Fatalf("unexpected CMY for (100,150,200): (%d,%d,%d)", cmy.C[1], cmy.M[1], cmy.Y[1])
	}

	// 4. RgbToMonoDarkness
	mono, err := lib.Image.RgbToMonoDarkness(rgb, 2, 1)
	if err != nil {
		t.Fatalf("RgbToMonoDarkness failed: %v", err)
	}
	if len(mono) != 2 || mono[0] != 0 || mono[1] == 0 {
		t.Fatalf("unexpected mono darkness: %v", mono)
	}

	// 5. VerticalLineBeautify
	const bw, bh uint32 = 5, 5
	lineRgba := make([]byte, bw*bh*4)
	for i := 0; i < int(bw*bh); i++ {
		lineRgba[i*4] = 255
		lineRgba[i*4+1] = 255
		lineRgba[i*4+2] = 255
		lineRgba[i*4+3] = 255
	}
	// Draw a 1px vertical black line at x=2
	for y := 0; y < int(bh); y++ {
		off := (y*int(bw) + 2) * 4
		lineRgba[off] = 0
		lineRgba[off+1] = 0
		lineRgba[off+2] = 0
		lineRgba[off+3] = 255
	}
	beautified, err := lib.Image.VerticalLineBeautify(lineRgba, bw, bh)
	if err != nil {
		t.Fatalf("VerticalLineBeautify failed: %v", err)
	}
	if len(beautified) != len(lineRgba) {
		t.Fatalf("unexpected beautified length: %d", len(beautified))
	}

	// 6. ComputeCanvasGeometry
	geom, err := lib.Image.ComputeCanvasGeometry(CanvasGeometryRequest{
		PaperWidthMM:  210,
		PaperHeightMM: 297,
		DpiX:          300,
		DpiY:          300,
		Borderless:    false,
		Nup:           4,
		SrcWidth:      1000,
		SrcHeight:     1500,
		RoundPageDims: true,
	})
	if err != nil {
		t.Fatalf("ComputeCanvasGeometry failed: %v", err)
	}
	if geom.NupSlots != 4 || len(geom.SlotRects) != 4 || geom.PageWidthPx <= 0 || geom.PageHeightPx <= 0 {
		t.Fatalf("unexpected CanvasGeometry: %+v", geom)
	}

	// 7. ExifOrientation & ApplyOrientation
	ori, err := lib.Image.ExifOrientation([]byte{0x00, 0x01, 0x02, 0x03})
	if err != nil {
		t.Fatalf("ExifOrientation failed: %v", err)
	}
	if ori != 1 {
		t.Fatalf("expected orientation 1, got %d", ori)
	}

	srcRGB := make([]byte, 3*2*3)
	for i := range srcRGB {
		srcRGB[i] = byte(i * 11)
	}
	rot, err := lib.Image.ApplyOrientation(srcRGB, 3, 2, 6)
	if err != nil {
		t.Fatalf("ApplyOrientation failed: %v", err)
	}
	if rot.Width != 2 || rot.Height != 3 || len(rot.Data) != len(srcRGB) {
		t.Fatalf("unexpected rotated result: %dx%d (%d bytes)", rot.Width, rot.Height, len(rot.Data))
	}
}

func TestHalftoneNamespace(t *testing.T) {
	lib := openTestLib(t)

	const w, h uint32 = 16, 8
	gray := make([]byte, w*h)
	for y := uint32(0); y < h; y++ {
		for x := uint32(0); x < w; x++ {
			gray[y*w+x] = byte((x*16 + y*16) % 256)
		}
	}

	// 1. Dither (Floyd-Steinberg)
	dithered, err := lib.Halftone.Dither(DitherFloydSteinberg, gray, w, h, 1, 128)
	if err != nil {
		t.Fatalf("Dither failed: %v", err)
	}
	if len(dithered) != len(gray) {
		t.Fatalf("unexpected dithered len: %d", len(dithered))
	}
	for i, v := range dithered {
		if v != 0 && v != 255 {
			t.Fatalf("non-binary dither output at %d: %d", i, v)
		}
	}

	// 2. DitherStrip (two strips with carryErrRow)
	carry := make([]int32, w)
	strip1, err := lib.Halftone.DitherStrip(DitherFloydSteinberg, gray[:4*w], w, 4, false, 1, 128, 0, carry)
	if err != nil {
		t.Fatalf("DitherStrip 1 failed: %v", err)
	}
	strip2, err := lib.Halftone.DitherStrip(DitherFloydSteinberg, gray[4*w:], w, 4, false, 1, 128, 4, carry)
	if err != nil {
		t.Fatalf("DitherStrip 2 failed: %v", err)
	}
	if len(strip1) != int(4*w) || len(strip2) != int(4*w) {
		t.Fatalf("unexpected strip lengths: %d, %d", len(strip1), len(strip2))
	}

	// 3. PackBitsMsb + UnpackBitsMsb round-trip
	plane, err := lib.Halftone.PackBitsMsb(dithered, w, h, 128)
	if err != nil {
		t.Fatalf("PackBitsMsb failed: %v", err)
	}
	if plane.Rows != h || plane.AlignedWidth < w || len(plane.PackedBits) == 0 {
		t.Fatalf("unexpected PackedBitPlane: %+v", plane)
	}
	unpacked, err := lib.Halftone.UnpackBitsMsb(plane, w)
	if err != nil {
		t.Fatalf("UnpackBitsMsb failed: %v", err)
	}
	if !bytes.Equal(unpacked, dithered) {
		t.Fatal("PackBitsMsb -> UnpackBitsMsb round-trip mismatch")
	}
}

func TestCodecNamespace(t *testing.T) {
	lib := openTestLib(t)

	// 1. T.82 (JBIG-1) band encode + decode round-trip
	const w, h uint32 = 32, 8
	ch := make([]byte, w*h)
	for i := range ch {
		if (i/4)%2 == 0 {
			ch[i] = 255
		}
	}
	plane, err := lib.Halftone.PackBitsMsb(ch, w, h, 128)
	if err != nil {
		t.Fatalf("PackBitsMsb failed: %v", err)
	}
	encoded, err := lib.Codec.T82EncodeBand(plane.PackedBits, plane.AlignedWidth, plane.Rows, T82Default)
	if err != nil {
		t.Fatalf("T82EncodeBand failed: %v", err)
	}
	if len(encoded) == 0 {
		t.Fatal("T82EncodeBand returned empty payload")
	}
	decoded, err := lib.Codec.T82DecodeBand(encoded, plane.AlignedWidth, plane.Rows, T82Default)
	if err != nil {
		t.Fatalf("T82DecodeBand failed: %v", err)
	}
	if !bytes.Equal(decoded, plane.PackedBits) {
		t.Fatal("T82EncodeBand -> T82DecodeBand round-trip mismatch")
	}

	// 2. LZO1X compress + decompress round-trip
	raw := bytes.Repeat([]byte("colorocket-go-purego-lzo1x-test-payload-"), 64)
	compressed, err := lib.Codec.Lzo1xCompress(raw)
	if err != nil {
		t.Fatalf("Lzo1xCompress failed: %v", err)
	}
	if len(compressed) == 0 || len(compressed) >= len(raw) {
		t.Fatalf("unexpected LZO1X compressed size: %d (raw=%d)", len(compressed), len(raw))
	}
	decompressed, err := lib.Codec.Lzo1xDecompress(compressed, len(raw))
	if err != nil {
		t.Fatalf("Lzo1xDecompress failed: %v", err)
	}
	if !bytes.Equal(decompressed, raw) {
		t.Fatal("Lzo1xCompress -> Lzo1xDecompress round-trip mismatch")
	}
}

func TestSublimationNamespace(t *testing.T) {
	lib := openTestLib(t)

	const w, h uint32 = 8, 4
	rgba := make([]byte, w*h*4)
	gray := make([]byte, w*h)
	for i := 0; i < int(w*h); i++ {
		rgba[i*4] = byte((i * 7) % 256)
		rgba[i*4+1] = byte((i * 13) % 256)
		rgba[i*4+2] = byte((i * 29) % 256)
		rgba[i*4+3] = 255
		gray[i] = byte((i * 17) % 256)
	}

	// 1. EncodeYmc
	ymc, err := lib.Sublimation.EncodeYmc(rgba, w, h)
	if err != nil {
		t.Fatalf("EncodeYmc failed: %v", err)
	}
	if ymc.Width != w || ymc.Height != h || len(ymc.Y) != int(w*h) || len(ymc.M) != int(w*h) || len(ymc.C) != int(w*h) {
		t.Fatalf("unexpected YmcPlanes: %+v", ymc)
	}

	// 2. EncodeKPlane
	kPlane, err := lib.Sublimation.EncodeKPlane(gray, w, h)
	if err != nil {
		t.Fatalf("EncodeKPlane failed: %v", err)
	}
	if len(kPlane) == 0 {
		t.Fatal("EncodeKPlane returned empty buffer")
	}

	spec := RibbonPlaneSpec{
		PrintSide:  0,
		Width:      w,
		Height:     h,
		RibbonType: 0,
		PrintMode:  0,
		HalfOffset: 0,
	}

	// 3. EncodeOPlane
	oPlane, err := lib.Sublimation.EncodeOPlane(spec)
	if err != nil {
		t.Fatalf("EncodeOPlane failed: %v", err)
	}
	if len(oPlane) == 0 {
		t.Fatal("EncodeOPlane returned empty buffer")
	}

	// 4. EncodeSPlane
	sPlane, err := lib.Sublimation.EncodeSPlane(gray, spec)
	if err != nil {
		t.Fatalf("EncodeSPlane failed: %v", err)
	}
	if len(sPlane) == 0 {
		t.Fatal("EncodeSPlane returned empty buffer")
	}

	// 5. EncodeWPlane
	wPlane, err := lib.Sublimation.EncodeWPlane(gray, spec)
	if err != nil {
		t.Fatalf("EncodeWPlane failed: %v", err)
	}
	if len(wPlane) == 0 {
		t.Fatal("EncodeWPlane returned empty buffer")
	}
}

func TestThermalNamespace(t *testing.T) {
	lib := openTestLib(t)
	profilePath, profileBytes := findTestProfile(t)

	opts := lib.Thermal.DefaultOptions()
	if opts.FrameWidth != 640 || opts.FrameHeight != 1024 {
		t.Fatalf("unexpected default frame size: %dx%d", opts.FrameWidth, opts.FrameHeight)
	}
	if opts.ChannelOrder != [3]int32{2, 1, 0} {
		t.Fatalf("unexpected default channel order: %v", opts.ChannelOrder)
	}

	opts.FitEnabled = false
	opts.SharpenEnabled = false
	opts.LutEnabled = false
	for i := range opts.Thermal {
		opts.Thermal[i].Enabled = false
	}

	eng, err := lib.Thermal.NewEngine(opts, nil, profileBytes, BackendDefault)
	if err != nil {
		t.Fatalf("NewEngine failed: %v", err)
	}
	defer eng.Close()

	if eng.Describe() == "" {
		t.Fatal("Describe() returned empty string")
	}

	const w, h int32 = 4, 3
	ow, oh, err := eng.OutSize(w, h)
	if err != nil {
		t.Fatalf("OutSize failed: %v", err)
	}
	if ow != w || oh != h {
		t.Fatalf("unexpected OutSize: %dx%d", ow, oh)
	}

	rgb := make([]byte, w*h*3)
	for i := range rgb {
		rgb[i] = byte((i*23 + 17) % 256)
	}

	resRGB, err := eng.Run(rgb, w, h)
	if err != nil {
		t.Fatalf("Run failed: %v", err)
	}
	if resRGB.Width != w || resRGB.Height != h || len(resRGB.Planes) != int(w*h*3) {
		t.Fatalf("unexpected Run output: %dx%d (%d bytes)", resRGB.Width, resRGB.Height, len(resRGB.Planes))
	}
	if len(resRGB.Plane(0)) != int(w*h) || len(resRGB.Plane(2)) != int(w*h) {
		t.Fatalf("unexpected Plane(i) lengths")
	}
	_ = eng.Notes() // verify Notes() call works cleanly

	stride := int(w)*4 + 8
	rgba := make([]byte, int(h)*stride)
	for y := 0; y < int(h); y++ {
		for x := 0; x < int(w); x++ {
			s := (y*int(w) + x) * 3
			d := y*stride + x*4
			rgba[d] = rgb[s]
			rgba[d+1] = rgb[s+1]
			rgba[d+2] = rgb[s+2]
			rgba[d+3] = 255
		}
	}

	resRGBA, err := eng.RunEx(rgba, w, h, stride, PixelRGBA8)
	if err != nil {
		t.Fatalf("RunEx failed: %v", err)
	}
	if !bytes.Equal(resRGB.Planes, resRGBA.Planes) {
		t.Fatal("Run and RunEx(RGBA8) produced different output")
	}

	// Reverse preview from thermal planes
	prev, err := eng.Preview(resRGB.Planes, resRGB.Width, resRGB.Height)
	if err != nil {
		t.Fatalf("Preview failed: %v", err)
	}
	if prev.Width != uint32(w) || prev.Height != uint32(h) || len(prev.RGB) != int(w*h*3) || prev.Method == "" {
		t.Fatalf("unexpected Preview result: %dx%d method=%q len=%d", prev.Width, prev.Height, prev.Method, len(prev.RGB))
	}

	// One-shot Convert using DstProfile path
	optsPath := opts
	optsPath.DstProfile = profilePath
	convRes, err := lib.Thermal.Convert(optsPath, rgb, w, h)
	if err != nil {
		t.Fatalf("Convert failed: %v", err)
	}
	if !bytes.Equal(convRes.Planes, resRGB.Planes) {
		t.Fatal("Convert produced different output than Engine.Run")
	}
}

func TestRegistryEnsureLibrary(t *testing.T) {
	archiveName, err := ArtifactName("9.9.9", "moxcms")
	if err != nil {
		t.Fatalf("ArtifactName failed: %v", err)
	}
	archiveNameBad, err := ArtifactName("9.9.8", "moxcms")
	if err != nil {
		t.Fatalf("ArtifactName failed: %v", err)
	}
	_, _, _, libName := platformArchiveInfo()
	payload := []byte("mock-colorocket-shared-library")

	var buf bytes.Buffer
	gz := gzip.NewWriter(&buf)
	tw := tar.NewWriter(gz)
	if err := tw.WriteHeader(&tar.Header{
		Name: "lib/" + libName,
		Mode: 0o755,
		Size: int64(len(payload)),
	}); err != nil {
		t.Fatal(err)
	}
	if _, err := tw.Write(payload); err != nil {
		t.Fatal(err)
	}
	_ = tw.Close()
	_ = gz.Close()
	archiveBytes := buf.Bytes()
	sum := sha256.Sum256(archiveBytes)
	shaHex := hex.EncodeToString(sum[:])

	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		switch r.URL.Path {
		case "/v9.9.9/" + archiveName:
			_, _ = w.Write(archiveBytes)
		case "/v9.9.9/SHA256SUMS":
			_, _ = fmt.Fprintf(w, "%s  %s\n", shaHex, archiveName)
		case "/v9.9.8/" + archiveNameBad:
			_, _ = w.Write(archiveBytes)
		case "/v9.9.8/SHA256SUMS":
			_, _ = fmt.Fprintf(w, "%s  %s\n", strings.Repeat("0", 64), archiveNameBad)
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	cacheDir := t.TempDir()
	path1, err := EnsureLibrary("9.9.9", "moxcms", srv.URL, cacheDir)
	if err != nil {
		t.Fatalf("EnsureLibrary failed: %v", err)
	}
	got, err := os.ReadFile(path1)
	if err != nil || !bytes.Equal(got, payload) {
		t.Fatalf("unexpected cached payload: %v", err)
	}
	if hits.Load() != 2 {
		t.Fatalf("expected 2 HTTP requests, got %d", hits.Load())
	}

	// Second call must hit cache (no additional HTTP requests).
	path2, err := EnsureLibrary("9.9.9", "moxcms", srv.URL, cacheDir)
	if err != nil || path2 != path1 || hits.Load() != 2 {
		t.Fatalf("cache reuse failed: path=%s err=%v hits=%d", path2, err, hits.Load())
	}

	// SHA-256 mismatch must fail.
	if _, err := EnsureLibrary("9.9.8", "moxcms", srv.URL, cacheDir); err == nil || !strings.Contains(err.Error(), "SHA-256 mismatch") {
		t.Fatalf("expected SHA-256 mismatch error, got %v", err)
	}

	// Verify COLOROCKET_LIB_DIR resolution works too.
	dir := filepath.Dir(path1)
	t.Setenv("COLOROCKET_LIB_PATH", "")
	t.Setenv("COLOROCKET_LIB_DIR", dir)
	resolved, err := resolveLibPath(Config{})
	if err != nil || resolved != path1 {
		t.Fatalf("COLOROCKET_LIB_DIR resolution failed: got %q err=%v want %q", resolved, err, path1)
	}
}
