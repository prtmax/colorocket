import 'dart:typed_data';

import 'backend.dart';
import 'registry.dart';
import 'types.dart';

/// Unified Colorocket v2.3.0 SDK root handle exposing all 6 isolated namespaces:
/// [color], [image], [halftone], [codec], [sublimation], and [thermal].
class Colorocket {
  Colorocket._(this._backend)
      : color = ColorocketColor._(_backend),
        image = ColorocketImage._(_backend),
        halftone = ColorocketHalftone._(_backend),
        codec = ColorocketCodec._(_backend),
        sublimation = ColorocketSublimation._(_backend),
        thermal = ColorocketThermal._(_backend);

  /// Open a Colorocket SDK handle.
  ///
  /// On native platforms (`dart:ffi`), resolves the shared library via:
  /// 1. Explicit [libraryPath]
  /// 2. `COLOROCKET_LIB_PATH` environment variable
  /// 3. `COLOROCKET_LIB_DIR` environment variable (+ [variant])
  /// 4. System dynamic library search path
  ///
  /// On Web (`dart:js_interop`), connects to an initialized `colorocket_wasm.wasm`
  /// module passed via [wasmModule] or exposed on `globalThis.colorocketWasm`.
  factory Colorocket.open({
    String? registry,
    String? variant,
    String? version,
    String? libraryPath,
    String? wasmUrl,
    Object? wasmModule,
  }) {
    final backend = openPlatformBackend(
      registry: registry,
      variant: variant,
      version: version,
      libraryPath: libraryPath,
      wasmUrl: wasmUrl,
      wasmModule: wasmModule,
    );
    return Colorocket._(backend);
  }

  final ColorocketBackend _backend;

  /// Resolved registry, variant, version, and library/WASM configuration.
  ColorocketConfig get config => _backend.config;

  /// Underlying native/WASM library version string (e.g. `"2.3.0"`).
  String get version => _backend.version();

  /// Directory containing the loaded shared library (or WASM URL on web).
  String get moduleDir => _backend.moduleDir();

  /// General ICC color management namespace (`colorocket-color`).
  final ColorocketColor color;

  /// General print image processing, orientation & canvas geometry namespace.
  final ColorocketImage image;

  /// Halftoning, dithering, and 1-bit MSB plane packing namespace.
  final ColorocketHalftone halftone;

  /// Print stream compression codecs (ITU-T T.82 / JBIG-1 and LZO1X).
  final ColorocketCodec codec;

  /// Dye-sublimation ribbon plane encoders (YMC, K, O, S, W).
  final ColorocketSublimation sublimation;

  /// Isolated proprietary thermal `rgb2cmy` pipeline namespace.
  final ColorocketThermal thermal;
}

/// General ICC color management namespace (`colorocket.color`).
class ColorocketColor {
  ColorocketColor._(this._backend);
  final ColorocketBackend _backend;

  /// Transform an RGBA8 image from [srcIcc] (`null`/empty = sRGB) to [dstIcc],
  /// preserving the alpha channel byte-for-byte (synchronous).
  Uint8List iccTransformRgbaSync({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.iccTransformRgbaSync(
        srcIcc: srcIcc,
        dstIcc: dstIcc,
        rgbaIn: rgbaIn,
        width: width,
        height: height,
        intent: intent,
        bpc: bpc,
        backend: backend,
      );

  /// Transform an RGBA8 image from [srcIcc] (`null`/empty = sRGB) to [dstIcc],
  /// preserving the alpha channel byte-for-byte (async via `Isolate.run` on native).
  Future<Uint8List> iccTransformRgba({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.iccTransformRgba(
        srcIcc: srcIcc,
        dstIcc: dstIcc,
        rgbaIn: rgbaIn,
        width: width,
        height: height,
        intent: intent,
        bpc: bpc,
        backend: backend,
      );

  /// Reverse-transform planar CMY device channels into sRGB RGB8 for visual
  /// preview (synchronous). Falls back to `255 - CMY` (`"1-CMY"`) when [dstIcc]
  /// is `null`/empty or lacks a reverse B2A table.
  PreviewResult cmyToSrgbPreviewSync({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.cmyToSrgbPreviewSync(
        dstIcc: dstIcc,
        c: c,
        m: m,
        y: y,
        width: width,
        height: height,
        backend: backend,
      );

  /// Reverse-transform planar CMY device channels into sRGB RGB8 for visual
  /// preview (async via `Isolate.run` on native).
  Future<PreviewResult> cmyToSrgbPreview({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.cmyToSrgbPreview(
        dstIcc: dstIcc,
        c: c,
        m: m,
        y: y,
        width: width,
        height: height,
        backend: backend,
      );

  /// Probe read-only metadata from an in-memory ICC profile (synchronous).
  ProfileInfo probeProfileSync(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.probeProfileSync(iccData, backend: backend);

  /// Probe read-only metadata from an in-memory ICC profile (async via `Isolate.run` on native).
  Future<ProfileInfo> probeProfile(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _backend.probeProfile(iccData, backend: backend);
}

/// General print image processing and geometry namespace (`colorocket.image`).
class ColorocketImage {
  ColorocketImage._(this._backend);
  final ColorocketBackend _backend;

  /// Composite [pixelCount] RGBA8 pixels onto an opaque white background (synchronous).
  Uint8List rgbaToRgbWhiteSync(Uint8List rgbaIn, int pixelCount) =>
      _backend.rgbaToRgbWhiteSync(rgbaIn, pixelCount);

  /// Composite [pixelCount] RGBA8 pixels onto an opaque white background (async).
  Future<Uint8List> rgbaToRgbWhite(Uint8List rgbaIn, int pixelCount) =>
      _backend.rgbaToRgbWhite(rgbaIn, pixelCount);

  /// Separate an RGB8 image into four 8-bit CMYK planes (synchronous).
  CmykPlanes rgbToCmykPlanesSync(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToCmykPlanesSync(rgbIn, width, height);

  /// Separate an RGB8 image into four 8-bit CMYK planes (async).
  Future<CmykPlanes> rgbToCmykPlanes(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToCmykPlanes(rgbIn, width, height);

  /// Separate an RGB8 image into three 8-bit CMY planes (synchronous).
  CmyPlanes rgbToCmyPlanesSync(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToCmyPlanesSync(rgbIn, width, height);

  /// Separate an RGB8 image into three 8-bit CMY planes (async).
  Future<CmyPlanes> rgbToCmyPlanes(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToCmyPlanes(rgbIn, width, height);

  /// Convert an RGB8 image into an 8-bit monochrome darkness plane (synchronous).
  Uint8List rgbToMonoDarknessSync(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToMonoDarknessSync(rgbIn, width, height);

  /// Convert an RGB8 image into an 8-bit monochrome darkness plane (async).
  Future<Uint8List> rgbToMonoDarkness(Uint8List rgbIn, int width, int height) =>
      _backend.rgbToMonoDarkness(rgbIn, width, height);

  /// Thicken isolated 1-pixel vertical opaque black lines in RGBA8 (synchronous).
  Uint8List verticalLineBeautifySync(Uint8List rgbaIn, int width, int height) =>
      _backend.verticalLineBeautifySync(rgbaIn, width, height);

  /// Thicken isolated 1-pixel vertical opaque black lines in RGBA8 (async).
  Future<Uint8List> verticalLineBeautify(
    Uint8List rgbaIn,
    int width,
    int height,
  ) =>
      _backend.verticalLineBeautify(rgbaIn, width, height);

  Uint8List sharpenUsmRgbaSync(Uint8List rgbaIn, int width, int height,
          {double amount = 1.2,
          double sigma = 1.2,
          int radius = 0,
          int threshold = 2}) =>
      _backend.sharpenUsmRgbaSync(rgbaIn, width, height,
          amount: amount, sigma: sigma, radius: radius, threshold: threshold);

  Future<Uint8List> sharpenUsmRgba(Uint8List rgbaIn, int width, int height,
          {double amount = 1.2,
          double sigma = 1.2,
          int radius = 0,
          int threshold = 2}) =>
      _backend.sharpenUsmRgba(rgbaIn, width, height,
          amount: amount, sigma: sigma, radius: radius, threshold: threshold);

  Uint8List sharpenLaplacian4RgbaSync(Uint8List rgbaIn, int width, int height,
          {int centerQ15 = 72094, int neighborQ15 = -9831}) =>
      _backend.sharpenLaplacian4RgbaSync(rgbaIn, width, height,
          centerQ15: centerQ15, neighborQ15: neighborQ15);

  Future<Uint8List> sharpenLaplacian4Rgba(Uint8List rgbaIn, int width, int height,
          {int centerQ15 = 72094, int neighborQ15 = -9831}) =>
      _backend.sharpenLaplacian4Rgba(rgbaIn, width, height,
          centerQ15: centerQ15, neighborQ15: neighborQ15);

  /// Compute N-up and borderless/bordered print canvas geometry (synchronous).
  CanvasGeometry computeCanvasGeometrySync(CanvasGeometryRequest request) =>
      _backend.computeCanvasGeometrySync(request);

  /// Compute N-up and borderless/bordered print canvas geometry (async).
  Future<CanvasGeometry> computeCanvasGeometry(CanvasGeometryRequest request) =>
      _backend.computeCanvasGeometry(request);

  /// Extract EXIF orientation (`1..=8`) from encoded JPEG/TIFF/PNG bytes (synchronous).
  int exifOrientationSync(Uint8List encodedBytes) =>
      _backend.exifOrientationSync(encodedBytes);

  /// Extract EXIF orientation (`1..=8`) from encoded JPEG/TIFF/PNG bytes (async).
  Future<int> exifOrientation(Uint8List encodedBytes) =>
      _backend.exifOrientation(encodedBytes);

  /// Apply EXIF orientation (`1..=8`) to a tightly packed RGB8 image (synchronous).
  OrientedImage applyOrientationSync(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) =>
      _backend.applyOrientationSync(rgb, width, height, orientation);

  /// Apply EXIF orientation (`1..=8`) to a tightly packed RGB8 image (async).
  Future<OrientedImage> applyOrientation(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) =>
      _backend.applyOrientation(rgb, width, height, orientation);
}

/// Halftoning, dithering, and 1-bit MSB bit-packing namespace (`colorocket.halftone`).
class ColorocketHalftone {
  ColorocketHalftone._(this._backend);
  final ColorocketBackend _backend;

  /// Dither a full raster image using [algorithm] (synchronous).
  Uint8List ditherSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) =>
      _backend.ditherSync(
        algorithm: algorithm,
        input: input,
        width: width,
        height: height,
        channels: channels,
        threshold: threshold,
      );

  /// Dither a full raster image using [algorithm] (async).
  Future<Uint8List> dither({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) =>
      _backend.dither(
        algorithm: algorithm,
        input: input,
        width: width,
        height: height,
        channels: channels,
        threshold: threshold,
      );

  /// Streaming strip-based dithering (synchronous).
  DitherStripResult ditherStripSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int rows,
    bool hasNextRow = false,
    required int channels,
    int threshold = 128,
    int rowOffset = 0,
    Int32List? carryErrRow,
  }) =>
      _backend.ditherStripSync(
        algorithm: algorithm,
        input: input,
        width: width,
        rows: rows,
        hasNextRow: hasNextRow,
        channels: channels,
        threshold: threshold,
        rowOffset: rowOffset,
        carryErrRow: carryErrRow,
      );

  /// Streaming strip-based dithering (async).
  Future<DitherStripResult> ditherStrip({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int rows,
    bool hasNextRow = false,
    required int channels,
    int threshold = 128,
    int rowOffset = 0,
    Int32List? carryErrRow,
  }) =>
      _backend.ditherStrip(
        algorithm: algorithm,
        input: input,
        width: width,
        rows: rows,
        hasNextRow: hasNextRow,
        channels: channels,
        threshold: threshold,
        rowOffset: rowOffset,
        carryErrRow: carryErrRow,
      );

  /// Pack an 8-bit grayscale channel into an MSB-first 1-bit [PackedBitPlane] (synchronous).
  PackedBitPlane packBitsMsbSync({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) =>
      _backend.packBitsMsbSync(
        channelIn: channelIn,
        width: width,
        rows: rows,
        threshold: threshold,
      );

  /// Pack an 8-bit grayscale channel into an MSB-first 1-bit [PackedBitPlane] (async).
  Future<PackedBitPlane> packBitsMsb({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) =>
      _backend.packBitsMsb(
        channelIn: channelIn,
        width: width,
        rows: rows,
        threshold: threshold,
      );

  /// Unpack an MSB-first 1-bit [PackedBitPlane] back into 8-bit (`0`/`255`) pixels (synchronous).
  Uint8List unpackBitsMsbSync(PackedBitPlane plane, int width) =>
      _backend.unpackBitsMsbSync(plane, width);

  /// Unpack an MSB-first 1-bit [PackedBitPlane] back into 8-bit (`0`/`255`) pixels (async).
  Future<Uint8List> unpackBitsMsb(PackedBitPlane plane, int width) =>
      _backend.unpackBitsMsb(plane, width);
}

/// Print stream compression codec namespace (`colorocket.codec`).
class ColorocketCodec {
  ColorocketCodec._(this._backend);
  final ColorocketBackend _backend;

  void _validateJpeg(Uint8List rgba, int width, int height, int quality) {
    if (width < 1 || width > 65535 || height < 1 || height > 65535) {
      throw const ColorocketException(
          ColorocketErrorCode.arg, 'JPEG dimensions must be 1 to 65535');
    }
    if (quality < 1 || quality > 100) {
      throw const ColorocketException(
          ColorocketErrorCode.arg, 'JPEG quality must be 1 to 100');
    }
    if (rgba.length != width * height * 4) {
      throw const ColorocketException(
          ColorocketErrorCode.arg, 'Expected width * height * 4 RGBA bytes');
    }
  }

  /// Encodes tightly packed RGBA8 as JPEG at [quality] 1–100. Alpha is ignored.
  Uint8List encodeJpegRgbaSync({
    required Uint8List rgba,
    required int width,
    required int height,
    required int quality,
    JpegChromaSubsampling chroma = JpegChromaSubsampling.yuv444,
    bool optimizeHuffman = true,
  }) {
    _validateJpeg(rgba, width, height, quality);
    return _backend.encodeJpegRgbaSync(
        rgba, width, height, quality, chroma, optimizeHuffman);
  }

  /// Asynchronous [encodeJpegRgbaSync]. Runs in an isolate on native platforms.
  Future<Uint8List> encodeJpegRgba({
    required Uint8List rgba,
    required int width,
    required int height,
    required int quality,
    JpegChromaSubsampling chroma = JpegChromaSubsampling.yuv444,
    bool optimizeHuffman = true,
  }) async {
    _validateJpeg(rgba, width, height, quality);
    return _backend.encodeJpegRgba(
        rgba, width, height, quality, chroma, optimizeHuffman);
  }

  /// Encode a 1-bit MSB-packed band into an ITU-T T.82 (JBIG-1) raw band payload (synchronous).
  Uint8List t82EncodeBandSync({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _backend.t82EncodeBandSync(
        packedBits: packedBits,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  /// Encode a 1-bit MSB-packed band into an ITU-T T.82 (JBIG-1) raw band payload (async).
  Future<Uint8List> t82EncodeBand({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _backend.t82EncodeBand(
        packedBits: packedBits,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  /// Decode an ITU-T T.82 (JBIG-1) raw band payload back into 1-bit MSB-packed bytes (synchronous).
  Uint8List t82DecodeBandSync({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _backend.t82DecodeBandSync(
        jbigPayload: jbigPayload,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  /// Decode an ITU-T T.82 (JBIG-1) raw band payload back into 1-bit MSB-packed bytes (async).
  Future<Uint8List> t82DecodeBand({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _backend.t82DecodeBand(
        jbigPayload: jbigPayload,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  /// Compress arbitrary bytes with LZO1X (synchronous).
  Uint8List lzo1xCompressSync(Uint8List input) =>
      _backend.lzo1xCompressSync(input);

  /// Compress arbitrary bytes with LZO1X (async).
  Future<Uint8List> lzo1xCompress(Uint8List input) =>
      _backend.lzo1xCompress(input);

  /// Decompress an LZO1X-compressed stream of [expectedLength] bytes (synchronous).
  Uint8List lzo1xDecompressSync(Uint8List input, int expectedLength) =>
      _backend.lzo1xDecompressSync(input, expectedLength);

  /// Decompress an LZO1X-compressed stream of [expectedLength] bytes (async).
  Future<Uint8List> lzo1xDecompress(Uint8List input, int expectedLength) =>
      _backend.lzo1xDecompress(input, expectedLength);
}

/// Dye-sublimation ribbon plane encoding namespace (`colorocket.sublimation`).
class ColorocketSublimation {
  ColorocketSublimation._(this._backend);
  final ColorocketBackend _backend;

  /// Encode opaque RGBA8 into column-major dye-sublimation Y/M/C planes (synchronous).
  YmcPlanes encodeYmcSync(Uint8List rgba, int width, int height) =>
      _backend.encodeYmcSync(rgba, width, height);

  /// Encode opaque RGBA8 into column-major dye-sublimation Y/M/C planes (async).
  Future<YmcPlanes> encodeYmc(Uint8List rgba, int width, int height) =>
      _backend.encodeYmc(rgba, width, height);

  /// Encode an 8-bit grayscale mask into an LZO1X-compressed sublimation K plane (synchronous).
  Uint8List encodeKPlaneSync(Uint8List gray, int width, int height) =>
      _backend.encodeKPlaneSync(gray, width, height);

  /// Encode an 8-bit grayscale mask into an LZO1X-compressed sublimation K plane (async).
  Future<Uint8List> encodeKPlane(Uint8List gray, int width, int height) =>
      _backend.encodeKPlane(gray, width, height);

  /// Encode a solid overcoat (O) ribbon plane (synchronous).
  Uint8List encodeOPlaneSync(RibbonPlaneSpec spec) =>
      _backend.encodeOPlaneSync(spec);

  /// Encode a solid overcoat (O) ribbon plane (async).
  Future<Uint8List> encodeOPlane(RibbonPlaneSpec spec) =>
      _backend.encodeOPlane(spec);

  /// Encode a silver (S) ribbon plane from an 8-bit grayscale mask (synchronous).
  Uint8List encodeSPlaneSync(Uint8List gray, RibbonPlaneSpec spec) =>
      _backend.encodeSPlaneSync(gray, spec);

  /// Encode a silver (S) ribbon plane from an 8-bit grayscale mask (async).
  Future<Uint8List> encodeSPlane(Uint8List gray, RibbonPlaneSpec spec) =>
      _backend.encodeSPlane(gray, spec);

  /// Encode a white (W) ribbon plane from an 8-bit grayscale mask (synchronous).
  Uint8List encodeWPlaneSync(Uint8List gray, RibbonPlaneSpec spec) =>
      _backend.encodeWPlaneSync(gray, spec);

  /// Encode a white (W) ribbon plane from an 8-bit grayscale mask (async).
  Future<Uint8List> encodeWPlane(Uint8List gray, RibbonPlaneSpec spec) =>
      _backend.encodeWPlane(gray, spec);
}

/// Isolated proprietary thermal `rgb2cmy` namespace (`colorocket.thermal`).
class ColorocketThermal {
  ColorocketThermal._(this._backend);
  final ColorocketBackend _backend;

  /// Create a reusable [ColorocketThermalEngine] instance.
  ///
  /// Remember to call [ColorocketThermalEngine.dispose] when finished to release
  /// native resources promptly.
  ColorocketThermalEngine createEngine({
    ThermalOptions? options,
    Uint8List? srcIcc,
    Uint8List? dstIcc,
    Uint8List? lutBytes,
    String? lutLabel,
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    if (lutLabel != null && lutLabel.contains('\u0000')) {
      throw const ColorocketException(
        ColorocketErrorCode.config,
        'lutLabel must not contain NUL',
      );
    }
    final engineBackend = _backend.createThermalEngine(
      options: options,
      srcIcc: srcIcc,
      dstIcc: dstIcc,
      lutBytes: lutBytes,
      lutLabel: lutLabel,
      backend: backend,
    );
    return ColorocketThermalEngine._(engineBackend);
  }
}

/// Reusable thermal `rgb2cmy` conversion engine handle.
class ColorocketThermalEngine {
  ColorocketThermalEngine._(this._backend);
  final ColorocketThermalEngineBackend _backend;

  /// Whether [dispose] has been called on this engine.
  bool get isDisposed => _backend.isDisposed;

  /// Query output dimensions for an input image of size [inWidth] x [inHeight].
  ThermalSize outSize(int inWidth, int inHeight) =>
      _backend.outSize(inWidth, inHeight);

  /// Convert tightly packed RGB8 pixels into 3 planar CMY/YMC buffers (synchronous).
  ThermalOutput runSync(Uint8List rgb, int width, int height) =>
      _backend.runSync(rgb, width, height);

  /// Convert tightly packed RGB8 pixels into 3 planar CMY/YMC buffers (async).
  Future<ThermalOutput> run(Uint8List rgb, int width, int height) =>
      _backend.run(rgb, width, height);

  /// Convert pixels with explicit row [stride] and [format] (synchronous).
  ThermalOutput runExSync({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) =>
      _backend.runExSync(
        pixels: pixels,
        width: width,
        height: height,
        stride: stride,
        format: format,
      );

  /// Convert pixels with explicit row [stride] and [format] (async).
  Future<ThermalOutput> runEx({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) =>
      _backend.runEx(
        pixels: pixels,
        width: width,
        height: height,
        stride: stride,
        format: format,
      );

  /// Reverse-transform thermal engine output planes back into sRGB RGB8 preview (synchronous).
  PreviewResult previewSync(ThermalOutput output) =>
      _backend.previewSync(output);

  /// Reverse-transform thermal engine output planes back into sRGB RGB8 preview (async).
  Future<PreviewResult> preview(ThermalOutput output) =>
      _backend.preview(output);

  /// Return a human-readable summary of the thermal engine configuration.
  String describe() => _backend.describe();

  /// Return diagnostic notes produced by the most recent run.
  String notes() => _backend.notes();

  /// Release native engine resources. Safe to call multiple times.
  void dispose() => _backend.dispose();
}
