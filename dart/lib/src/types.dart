import 'dart:typed_data';

/// C ABI version expected by this SDK.
const int colorocketAbiVersion = 2;

/// SDK version string.
const String colorocketSdkVersion = '2.3.0';

/// Maximum number of inline N-up slot rectangles in [CanvasGeometry].
const int colorocketMaxNupSlots = 64;

/// Unified status and error codes matching `COLOROCKET_OK` / `COLOROCKET_E_*`.
enum ColorocketErrorCode {
  ok(0),
  arg(1),
  buffer(2),
  config(3),
  run(4),
  io(5),
  codec(6);

  const ColorocketErrorCode(this.value);
  final int value;

  static ColorocketErrorCode fromValue(int value) {
    for (final code in values) {
      if (code.value == value) return code;
    }
    return ColorocketErrorCode.run;
  }
}

/// Exception thrown when a Colorocket native or WASM call fails.
class ColorocketException implements Exception {
  const ColorocketException(this.code, this.message);

  final ColorocketErrorCode code;
  final String message;

  @override
  String toString() => 'ColorocketException(${code.name}, code=${code.value}): $message';
}

/// JPEG chroma resolution matching `COLOROCKET_JPEG_CHROMA_*`.
enum JpegChromaSubsampling {
  yuv444(0),
  yuv420(1);

  const JpegChromaSubsampling(this.value);
  final int value;
}

/// Input pixel layout matching `COLOROCKET_PIXEL_*`.
enum PixelFormat {
  rgb8(0),
  rgba8(1),
  bgra8(2),
  rgbx8(3);

  const PixelFormat(this.value);
  final int value;

  int get bytesPerPixel => this == PixelFormat.rgb8 ? 3 : 4;
}

/// Runtime ICC backend selector matching `COLOROCKET_BACKEND_*`.
enum IccBackend {
  defaultBackend(0),
  moxcms(1),
  lcms2(2);

  const IccBackend(this.value);
  final int value;
}

/// ICC rendering intent matching `COLOROCKET_INTENT_*`.
enum IccIntent {
  perceptual(0),
  relativeColorimetric(1),
  saturation(2),
  absoluteColorimetric(3);

  const IccIntent(this.value);
  final int value;
}

/// K-channel handling for CMYK destination profiles matching `COLOROCKET_BLACK_*`.
enum BlackMode {
  fold(0),
  drop(1);

  const BlackMode(this.value);
  final int value;
}

/// Geometry scaling basis axis matching `COLOROCKET_FIT_BASIS_*`.
enum FitBasis {
  height(0),
  width(1);

  const FitBasis(this.value);
  final int value;
}

/// Thermal history subtraction mode matching `COLOROCKET_THERMAL_*`.
enum ThermalMode {
  additive(0),
  relative(1);

  const ThermalMode(this.value);
  final int value;
}

/// Halftoning / dithering algorithms matching `COLOROCKET_DITHER_*`.
enum DitherAlgorithm {
  threshold(0),
  floydSteinberg(1),
  vendorRgbLut(2),
  vendorMonoSerpentine(3),
  bayer8x8Inkjet(4),
  bayer8x8Sublimation(5),
  textLineEnhance(6);

  const DitherAlgorithm(this.value);
  final int value;
}

/// ITU-T T.82 (JBIG-1) option bitflags matching `COLOROCKET_T82_*`.
abstract final class T82Options {
  static const int tpbon = 8;
  static const int lrltwo = 64;
  static const int defaultOptions = 72;
}

/// Read-only metadata probed from an ICC profile header.
class ProfileInfo {
  const ProfileInfo({
    required this.colorspace,
    required this.deviceClass,
    required this.pcs,
    required this.description,
    required this.channels,
  });

  final String colorspace;
  final String deviceClass;
  final String pcs;
  final String description;
  final int channels;

  @override
  String toString() =>
      'ProfileInfo(colorspace: $colorspace, deviceClass: $deviceClass, '
      'pcs: $pcs, description: $description, channels: $channels)';
}

/// Result of reverse CMY -> sRGB preview conversion.
class PreviewResult {
  const PreviewResult({
    required this.rgb,
    required this.width,
    required this.height,
    required this.method,
  });

  final Uint8List rgb;
  final int width;
  final int height;
  final String method;
}

/// Separated 8-bit CMYK planes.
class CmykPlanes {
  const CmykPlanes({
    required this.c,
    required this.m,
    required this.y,
    required this.k,
    required this.width,
    required this.height,
  });

  final Uint8List c;
  final Uint8List m;
  final Uint8List y;
  final Uint8List k;
  final int width;
  final int height;
}

/// Separated 8-bit CMY planes.
class CmyPlanes {
  const CmyPlanes({
    required this.c,
    required this.m,
    required this.y,
    required this.width,
    required this.height,
  });

  final Uint8List c;
  final Uint8List m;
  final Uint8List y;
  final int width;
  final int height;
}

/// Column-major dye-sublimation Y/M/C planes.
class YmcPlanes {
  const YmcPlanes({
    required this.y,
    required this.m,
    required this.c,
    required this.width,
    required this.height,
  });

  final Uint8List y;
  final Uint8List m;
  final Uint8List c;
  final int width;
  final int height;
}

/// MSB-first 1-bit packed plane result.
class PackedBitPlane {
  const PackedBitPlane({
    required this.packedBits,
    required this.alignedWidth,
    required this.stride,
    required this.rows,
    required this.dotCount,
  });

  final Uint8List packedBits;
  final int alignedWidth;
  final int stride;
  final int rows;
  final int dotCount;
}

/// Result of applying an EXIF orientation transform to an RGB8 image.
class OrientedImage {
  const OrientedImage({
    required this.rgb,
    required this.width,
    required this.height,
  });

  final Uint8List rgb;
  final int width;
  final int height;
}

/// Result of streaming strip-based dithering.
class DitherStripResult {
  const DitherStripResult({
    required this.data,
    this.carryErrRow,
  });

  final Uint8List data;
  final Int32List? carryErrRow;
}

/// Integer rectangle inside a raster canvas.
class CanvasRect {
  const CanvasRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final int x;
  final int y;
  final int width;
  final int height;

  factory CanvasRect.fromJson(Map<String, dynamic> json) => CanvasRect(
        x: (json['x'] as num).toInt(),
        y: (json['y'] as num).toInt(),
        width: (json['width'] as num).toInt(),
        height: (json['height'] as num).toInt(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CanvasRect &&
          x == other.x &&
          y == other.y &&
          width == other.width &&
          height == other.height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => 'CanvasRect(x: $x, y: $y, width: $width, height: $height)';
}

/// Request parameters for [ColorocketImage.computeCanvasGeometry].
class CanvasGeometryRequest {
  const CanvasGeometryRequest({
    required this.paperWidthMm,
    required this.paperHeightMm,
    required this.dpiX,
    required this.dpiY,
    this.borderless = false,
    this.nup = 1,
    this.srcWidth = 0,
    this.srcHeight = 0,
    this.roundPageDims = false,
  });

  final double paperWidthMm;
  final double paperHeightMm;
  final int dpiX;
  final int dpiY;
  final bool borderless;
  final int nup;
  final int srcWidth;
  final int srcHeight;
  final bool roundPageDims;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'paper_width_mm': paperWidthMm,
        'paper_height_mm': paperHeightMm,
        'dpi_x': dpiX,
        'dpi_y': dpiY,
        'borderless': borderless,
        'nup': nup,
        if (srcWidth > 0) 'src_width': srcWidth,
        if (srcHeight > 0) 'src_height': srcHeight,
        'round_page_dims': roundPageDims,
      };
}

/// Computed N-up and borderless/bordered print canvas geometry.
class CanvasGeometry {
  const CanvasGeometry({
    required this.pageWidthPx,
    required this.pageHeightPx,
    required this.alignedWidthPx,
    required this.canvasWidthPx,
    required this.canvasHeightPx,
    required this.nupCols,
    required this.nupRows,
    required this.nupSlots,
    required this.printableRect,
    required this.slotRects,
    required this.rotateSource,
  });

  final int pageWidthPx;
  final int pageHeightPx;
  final int alignedWidthPx;
  final int canvasWidthPx;
  final int canvasHeightPx;
  final int nupCols;
  final int nupRows;
  final int nupSlots;
  final CanvasRect printableRect;
  final List<CanvasRect> slotRects;
  final bool rotateSource;

  factory CanvasGeometry.fromJson(Map<String, dynamic> json) {
    final slots = (json['slot_rects'] as List<dynamic>)
        .map((e) => CanvasRect.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    return CanvasGeometry(
      pageWidthPx: (json['page_width_px'] as num).toInt(),
      pageHeightPx: (json['page_height_px'] as num).toInt(),
      alignedWidthPx: (json['aligned_width_px'] as num).toInt(),
      canvasWidthPx: (json['canvas_width_px'] as num).toInt(),
      canvasHeightPx: (json['canvas_height_px'] as num).toInt(),
      nupCols: (json['nup_cols'] as num).toInt(),
      nupRows: (json['nup_rows'] as num).toInt(),
      nupSlots: (json['nup_slots'] as num).toInt(),
      printableRect:
          CanvasRect.fromJson(json['printable_rect'] as Map<String, dynamic>),
      slotRects: slots,
      rotateSource: json['rotate_source'] as bool,
    );
  }
}

/// Ribbon plane specification for dye-sublimation O/S/W plane encoders.
class RibbonPlaneSpec {
  const RibbonPlaneSpec({
    required this.printSide,
    required this.width,
    required this.height,
    required this.ribbonType,
    required this.printMode,
    this.halfOffset = 0,
  });

  final int printSide;
  final int width;
  final int height;
  final int ribbonType;
  final int printMode;
  final int halfOffset;
}

/// Per-channel 7-tap thermal history compensation parameters.
class ThermalChannelParams {
  const ThermalChannelParams({
    this.enabled,
    this.mode,
    this.weight,
    this.keepRatio,
    this.up3,
    this.up2,
    this.up2s,
    this.up1,
    this.up1s,
    this.cur,
    this.dn,
  });

  final bool? enabled;
  final ThermalMode? mode;
  final double? weight;
  final double? keepRatio;
  final double? up3;
  final double? up2;
  final double? up2s;
  final double? up1;
  final double? up1s;
  final double? cur;
  final double? dn;
}

/// Configuration options for the thermal `rgb2cmy` engine.
///
/// Any `null` field inherits the native engine default initialized via
/// `colorocket_thermal_options_init_ex`.
class ThermalOptions {
  const ThermalOptions({
    this.frameWidth,
    this.frameHeight,
    this.fitEnabled,
    this.fitBasis,
    this.rotateLandscape,
    this.paperRgb,
    this.sharpenEnabled,
    this.sharpenRadius,
    this.sharpenThreshold,
    this.sharpenAmount,
    this.sharpenSigma,
    this.srcProfile,
    this.dstProfile,
    this.intent,
    this.blackPointCompensation,
    this.noPrecalc,
    this.blackMode,
    this.blackWeight,
    this.lutEnabled,
    this.channelOrder,
    this.lutFile,
    this.thermal,
  });

  final int? frameWidth;
  final int? frameHeight;
  final bool? fitEnabled;
  final FitBasis? fitBasis;
  final bool? rotateLandscape;
  final List<int>? paperRgb;
  final bool? sharpenEnabled;
  final int? sharpenRadius;
  final int? sharpenThreshold;
  final double? sharpenAmount;
  final double? sharpenSigma;
  final String? srcProfile;
  final String? dstProfile;
  final IccIntent? intent;
  final bool? blackPointCompensation;
  final bool? noPrecalc;
  final BlackMode? blackMode;
  final List<double>? blackWeight;
  final bool? lutEnabled;
  final List<int>? channelOrder;
  final String? lutFile;
  final List<ThermalChannelParams>? thermal;

  Map<String, dynamic> toWasmJson() {
    final channels = thermal;
    if (channels != null && channels.length != 3) {
      throw ArgumentError.value(channels, 'thermal', 'Expected C, M, Y');
    }
    return <String, dynamic>{
        if (frameWidth != null) 'frame_width': frameWidth,
        if (frameHeight != null) 'frame_height': frameHeight,
        if (fitEnabled != null) 'fit_enabled': fitEnabled,
        if (fitBasis != null) 'fit_basis': fitBasis!.value,
        if (rotateLandscape != null) 'rotate_landscape': rotateLandscape,
        if (paperRgb != null) 'paper_rgb': paperRgb,
        if (sharpenEnabled != null) 'sharpen_enabled': sharpenEnabled,
        if (sharpenAmount != null) 'sharpen_amount': sharpenAmount,
        if (sharpenSigma != null) 'sharpen_sigma': sharpenSigma,
        if (sharpenRadius != null) 'sharpen_radius': sharpenRadius,
        if (sharpenThreshold != null) 'sharpen_threshold': sharpenThreshold,
        if (srcProfile != null) 'src_profile': srcProfile,
        if (dstProfile != null) 'dst_profile': dstProfile,
        if (lutFile != null) 'lut_file': lutFile,
        if (intent != null) 'intent': intent!.value,
        if (blackPointCompensation != null)
          'black_point_compensation': blackPointCompensation,
        if (noPrecalc != null) 'no_precalc': noPrecalc,
        if (blackMode != null) 'black_mode': blackMode!.value,
        if (blackWeight != null) 'black_weight': blackWeight,
        if (lutEnabled != null) 'lut_enabled': lutEnabled,
        if (channelOrder != null) 'channel_order': channelOrder,
        if (channels != null) ...<String, dynamic>{
          'thermal_enabled': channels.map((t) => t.enabled).toList(),
          'thermal_mode': channels.map((t) => t.mode?.value).toList(),
          'thermal_weight': channels.map((t) => t.weight).toList(),
          'thermal_keep_ratio': channels.map((t) => t.keepRatio).toList(),
          'thermal_up3': channels.map((t) => t.up3).toList(),
          'thermal_up2': channels.map((t) => t.up2).toList(),
          'thermal_up2s': channels.map((t) => t.up2s).toList(),
          'thermal_up1': channels.map((t) => t.up1).toList(),
          'thermal_up1s': channels.map((t) => t.up1s).toList(),
          'thermal_cur': channels.map((t) => t.cur).toList(),
          'thermal_dn': channels.map((t) => t.dn).toList(),
        },
      };
  }
}

/// Output dimensions returned by [ColorocketThermalEngine.outSize].
class ThermalSize {
  const ThermalSize({required this.width, required this.height});

  final int width;
  final int height;

  int get planeBytes => width * height;
  int get totalBytes => width * height * 3;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThermalSize && width == other.width && height == other.height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'ThermalSize($width x $height)';
}

/// Output planes returned by [ColorocketThermalEngine.run] / [ColorocketThermalEngine.runEx].
class ThermalOutput {
  const ThermalOutput({
    required this.planes,
    required this.width,
    required this.height,
    this.notes = '',
  });

  /// Concatenated 3 output planes in the engine's `channelOrder` (`3 * width * height` bytes).
  final Uint8List planes;
  final int width;
  final int height;
  final String notes;

  int get planeSize => width * height;

  /// Slice of the first output plane (`0 .. width*height`).
  Uint8List plane(int index) {
    if (index < 0 || index > 2) {
      throw RangeError.range(index, 0, 2, 'index');
    }
    final size = planeSize;
    return Uint8List.sublistView(planes, index * size, (index + 1) * size);
  }
}
