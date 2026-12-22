import 'dart:typed_data';

import 'backend_stub.dart'
    if (dart.library.ffi) 'backend_native.dart'
    if (dart.library.js_interop) 'backend_web.dart' as platform;
import 'registry.dart';
import 'types.dart';

/// Platform-agnostic backend contract implemented by native FFI and Web WASM.
abstract class ColorocketBackend {
  ColorocketConfig get config;

  String version();

  String moduleDir();

  // ---- color ----
  Uint8List iccTransformRgbaSync({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  });

  Future<Uint8List> iccTransformRgba({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  });

  PreviewResult cmyToSrgbPreviewSync({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  });

  Future<PreviewResult> cmyToSrgbPreview({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  });

  ProfileInfo probeProfileSync(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  });

  Future<ProfileInfo> probeProfile(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  });

  // ---- image ----
  Uint8List rgbaToRgbWhiteSync(Uint8List rgbaIn, int pixelCount);
  Future<Uint8List> rgbaToRgbWhite(Uint8List rgbaIn, int pixelCount);

  CmykPlanes rgbToCmykPlanesSync(Uint8List rgbIn, int width, int height);
  Future<CmykPlanes> rgbToCmykPlanes(Uint8List rgbIn, int width, int height);

  CmyPlanes rgbToCmyPlanesSync(Uint8List rgbIn, int width, int height);
  Future<CmyPlanes> rgbToCmyPlanes(Uint8List rgbIn, int width, int height);

  Uint8List rgbToMonoDarknessSync(Uint8List rgbIn, int width, int height);
  Future<Uint8List> rgbToMonoDarkness(Uint8List rgbIn, int width, int height);

  Uint8List verticalLineBeautifySync(Uint8List rgbaIn, int width, int height);
  Future<Uint8List> verticalLineBeautify(
      Uint8List rgbaIn, int width, int height);

  Uint8List sharpenUsmRgbaSync(Uint8List rgbaIn, int width, int height,
      {double amount = 1.2,
      double sigma = 1.2,
      int radius = 0,
      int threshold = 2});
  Future<Uint8List> sharpenUsmRgba(Uint8List rgbaIn, int width, int height,
      {double amount = 1.2,
      double sigma = 1.2,
      int radius = 0,
      int threshold = 2});
  Uint8List sharpenLaplacian4RgbaSync(Uint8List rgbaIn, int width, int height,
      {int centerQ15 = 72094, int neighborQ15 = -9831});
  Future<Uint8List> sharpenLaplacian4Rgba(Uint8List rgbaIn, int width, int height,
      {int centerQ15 = 72094, int neighborQ15 = -9831});

  CanvasGeometry computeCanvasGeometrySync(CanvasGeometryRequest request);
  Future<CanvasGeometry> computeCanvasGeometry(CanvasGeometryRequest request);

  int exifOrientationSync(Uint8List encodedBytes);
  Future<int> exifOrientation(Uint8List encodedBytes);

  OrientedImage applyOrientationSync(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  );
  Future<OrientedImage> applyOrientation(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  );

  // ---- halftone ----
  Uint8List ditherSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  });

  Future<Uint8List> dither({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  });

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
  });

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
  });

  PackedBitPlane packBitsMsbSync({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  });

  Future<PackedBitPlane> packBitsMsb({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  });

  Uint8List unpackBitsMsbSync(PackedBitPlane plane, int width);
  Future<Uint8List> unpackBitsMsb(PackedBitPlane plane, int width);

  // ---- codec ----
  Uint8List encodeJpegRgbaSync(Uint8List rgba, int width, int height,
      int quality, JpegChromaSubsampling chroma, bool optimizeHuffman);

  Future<Uint8List> encodeJpegRgba(Uint8List rgba, int width, int height,
      int quality, JpegChromaSubsampling chroma, bool optimizeHuffman);

  Uint8List t82EncodeBandSync({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  });

  Future<Uint8List> t82EncodeBand({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  });

  Uint8List t82DecodeBandSync({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  });

  Future<Uint8List> t82DecodeBand({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  });

  Uint8List lzo1xCompressSync(Uint8List input);
  Future<Uint8List> lzo1xCompress(Uint8List input);

  Uint8List lzo1xDecompressSync(Uint8List input, int expectedLength);
  Future<Uint8List> lzo1xDecompress(Uint8List input, int expectedLength);

  // ---- sublimation ----
  YmcPlanes encodeYmcSync(Uint8List rgba, int width, int height);
  Future<YmcPlanes> encodeYmc(Uint8List rgba, int width, int height);

  Uint8List encodeKPlaneSync(Uint8List gray, int width, int height);
  Future<Uint8List> encodeKPlane(Uint8List gray, int width, int height);

  Uint8List encodeOPlaneSync(RibbonPlaneSpec spec);
  Future<Uint8List> encodeOPlane(RibbonPlaneSpec spec);

  Uint8List encodeSPlaneSync(Uint8List gray, RibbonPlaneSpec spec);
  Future<Uint8List> encodeSPlane(Uint8List gray, RibbonPlaneSpec spec);

  Uint8List encodeWPlaneSync(Uint8List gray, RibbonPlaneSpec spec);
  Future<Uint8List> encodeWPlane(Uint8List gray, RibbonPlaneSpec spec);

  // ---- thermal ----
  ColorocketThermalEngineBackend createThermalEngine({
    ThermalOptions? options,
    Uint8List? srcIcc,
    Uint8List? dstIcc,
    Uint8List? lutBytes,
    String? lutLabel,
    IccBackend backend = IccBackend.defaultBackend,
  });
}

/// Platform-agnostic backend contract for an isolated thermal `rgb2cmy` engine.
abstract class ColorocketThermalEngineBackend {
  bool get isDisposed;

  ThermalSize outSize(int inWidth, int inHeight);

  ThermalOutput runSync(Uint8List rgb, int width, int height);
  Future<ThermalOutput> run(Uint8List rgb, int width, int height);

  ThermalOutput runExSync({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  });

  Future<ThermalOutput> runEx({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  });

  PreviewResult previewSync(ThermalOutput output);
  Future<PreviewResult> preview(ThermalOutput output);

  String describe();
  String notes();
  void dispose();
}

/// Opens the platform-appropriate [ColorocketBackend] (native FFI or Web WASM).
ColorocketBackend openPlatformBackend({
  String? registry,
  String? variant,
  String? version,
  String? libraryPath,
  String? wasmUrl,
  Object? wasmModule,
}) {
  return platform.openBackend(
    registry: registry,
    variant: variant,
    version: version,
    libraryPath: libraryPath,
    wasmUrl: wasmUrl,
    wasmModule: wasmModule,
  );
}
