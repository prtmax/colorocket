import 'dart:ffi';

import 'package:ffi/ffi.dart';

// ---------------------------------------------------------------------------
// Native C structs matching c/include/colorocket/colorocket.h (ABI v2)
// ---------------------------------------------------------------------------

final class NativeThermalEngine extends Opaque {}

final class NativeColorocketBuffer extends Struct {
  external Pointer<Uint8> data;

  @Size()
  external int len;
}

final class NativePackedBitPlane extends Struct {
  external NativeColorocketBuffer packedBits;

  @Uint32()
  external int alignedWidth;

  @Uint32()
  external int stride;

  @Uint32()
  external int rows;

  @Uint32()
  external int dotCount;
}

final class NativeProfileInfo extends Struct {
  @Array(16)
  external Array<Uint8> colorspace;

  @Array(16)
  external Array<Uint8> deviceClass;

  @Array(16)
  external Array<Uint8> pcs;

  @Array(256)
  external Array<Uint8> description;

  @Uint32()
  external int channels;
}

final class NativeCanvasGeometryRequest extends Struct {
  @Double()
  external double paperWidthMm;

  @Double()
  external double paperHeightMm;

  @Int32()
  external int dpiX;

  @Int32()
  external int dpiY;

  @Int32()
  external int borderless;

  @Int32()
  external int nup;

  @Int32()
  external int srcWidth;

  @Int32()
  external int srcHeight;

  @Int32()
  external int roundPageDims;
}

final class NativeCanvasRect extends Struct {
  @Int32()
  external int x;

  @Int32()
  external int y;

  @Int32()
  external int width;

  @Int32()
  external int height;
}

final class NativeCanvasGeometry extends Struct {
  @Int32()
  external int pageWidthPx;

  @Int32()
  external int pageHeightPx;

  @Int32()
  external int alignedWidthPx;

  @Int32()
  external int canvasWidthPx;

  @Int32()
  external int canvasHeightPx;

  @Int32()
  external int nupCols;

  @Int32()
  external int nupRows;

  @Int32()
  external int nupSlots;

  external NativeCanvasRect printableRect;

  @Uint32()
  external int slotCount;

  @Array(64)
  external Array<NativeCanvasRect> slotRects;

  @Int32()
  external int rotateSource;
}

final class NativeRibbonPlaneSpec extends Struct {
  @Int32()
  external int printSide;

  @Uint32()
  external int width;

  @Uint32()
  external int height;

  @Int32()
  external int ribbonType;

  @Int32()
  external int printMode;

  @Int32()
  external int halfOffset;
}

final class NativeThermal extends Struct {
  @Int32()
  external int enabled;

  @Int32()
  external int mode;

  @Double()
  external double weight;

  @Double()
  external double keepRatio;

  @Double()
  external double up3;

  @Double()
  external double up2;

  @Double()
  external double up2s;

  @Double()
  external double up1;

  @Double()
  external double up1s;

  @Double()
  external double cur;

  @Double()
  external double dn;
}

final class NativeThermalOptions extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int abiVersion;

  @Int32()
  external int frameWidth;

  @Int32()
  external int frameHeight;

  @Int32()
  external int fitEnabled;

  @Int32()
  external int fitBasis;

  @Int32()
  external int rotateLandscape;

  @Array(3)
  external Array<Uint8> paperRgb;

  @Uint8()
  external int reserved0;

  @Int32()
  external int sharpenEnabled;

  @Int32()
  external int sharpenRadius;

  @Int32()
  external int sharpenThreshold;

  @Double()
  external double sharpenAmount;

  @Double()
  external double sharpenSigma;

  external Pointer<Utf8> srcProfile;
  external Pointer<Utf8> dstProfile;

  @Int32()
  external int intent;

  @Int32()
  external int blackPointCompensation;

  @Int32()
  external int noPrecalc;

  @Int32()
  external int blackMode;

  @Array(3)
  external Array<Double> blackWeight;

  @Int32()
  external int lutEnabled;

  @Array(3)
  external Array<Int32> channelOrder;

  external Pointer<Utf8> lutFile;

  @Array(3)
  external Array<NativeThermal> thermal;

  external Pointer<Uint8> lutBytes;

  @Size()
  external int lutLen;

  external Pointer<Utf8> lutLabel;
}

// ---------------------------------------------------------------------------
// Function typedefs for all 42 exported C ABI symbols
// ---------------------------------------------------------------------------

// Core / Memory (5)
typedef _VersionC = Pointer<Utf8> Function();
typedef _VersionDart = Pointer<Utf8> Function();

typedef _LastErrorC = Pointer<Utf8> Function();
typedef _LastErrorDart = Pointer<Utf8> Function();

typedef _LastErrorCodeC = Int32 Function();
typedef _LastErrorCodeDart = int Function();

typedef _ModuleDirC = Int32 Function(Pointer<Utf8>, Int32);
typedef _ModuleDirDart = int Function(Pointer<Utf8>, int);

typedef _BufferFreeC = Void Function(Pointer<NativeColorocketBuffer>);
typedef _BufferFreeDart = void Function(Pointer<NativeColorocketBuffer>);

// General ICC (3)
typedef _IccProbeC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Int32,
  Pointer<NativeProfileInfo>,
);
typedef _IccProbeDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<NativeProfileInfo>,
);

typedef _IccTransformRgbaC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Pointer<Uint8>,
  Size,
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Int32,
  Int32,
  Int32,
  Pointer<Uint8>,
  Size,
);
typedef _IccTransformRgbaDart = int Function(
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
);

typedef _IccCmyToSrgbPreviewC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Utf8>,
  Size,
);
typedef _IccCmyToSrgbPreviewDart = int Function(
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Utf8>,
  int,
);

// General Image & Geometry (8)
typedef _ImgRgbaToRgbWhiteC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Pointer<Uint8>,
  Size,
);
typedef _ImgRgbaToRgbWhiteDart = int Function(
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
);

typedef _ImgRgbToCmykPlanesC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Size,
);
typedef _ImgRgbToCmykPlanesDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
);

typedef _ImgRgbToCmyPlanesC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Size,
);
typedef _ImgRgbToCmyPlanesDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
);

typedef _ImgRgbToMonoDarknessC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Size,
);
typedef _ImgRgbToMonoDarknessDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
);

typedef _ImgVerticalLineBeautifyC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Size,
);
typedef _ImgVerticalLineBeautifyDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
);

typedef _ImgSharpenUsmRgbaC = Int32 Function(Pointer<Uint8>, Uint32, Uint32,
    Double, Double, Uint32, Uint8, Pointer<Uint8>, Size);
typedef _ImgSharpenUsmRgbaDart = int Function(
    Pointer<Uint8>, int, int, double, double, int, int, Pointer<Uint8>, int);
typedef _ImgSharpenLaplacian4RgbaC = Int32 Function(
    Pointer<Uint8>, Uint32, Uint32, Int32, Int32, Pointer<Uint8>, Size);
typedef _ImgSharpenLaplacian4RgbaDart = int Function(
    Pointer<Uint8>, int, int, int, int, Pointer<Uint8>, int);

typedef _ImgCanvasGeometryC = Int32 Function(
  Pointer<NativeCanvasGeometryRequest>,
  Pointer<NativeCanvasGeometry>,
);
typedef _ImgCanvasGeometryDart = int Function(
  Pointer<NativeCanvasGeometryRequest>,
  Pointer<NativeCanvasGeometry>,
);

typedef _ImgExifOrientationC = Int32 Function(
  Pointer<Void>,
  Size,
  Pointer<Int32>,
);
typedef _ImgExifOrientationDart = int Function(
  Pointer<Void>,
  int,
  Pointer<Int32>,
);

typedef _ImgApplyOrientationC = Int32 Function(
  Pointer<Uint8>,
  Int32,
  Int32,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Int32>,
  Pointer<Int32>,
);
typedef _ImgApplyOrientationDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Int32>,
  Pointer<Int32>,
);

// Halftoning & Bit Packing (4)
typedef _HalftoneDitherC = Int32 Function(
  Int32,
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Uint8,
  Uint8,
  Pointer<Uint8>,
  Size,
);
typedef _HalftoneDitherDart = int Function(
  int,
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
);

typedef _HalftoneDitherStripC = Int32 Function(
  Int32,
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Int32,
  Uint8,
  Uint8,
  Uint32,
  Pointer<Int32>,
  Size,
  Pointer<Uint8>,
  Size,
);
typedef _HalftoneDitherStripDart = int Function(
  int,
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  int,
  int,
  Pointer<Int32>,
  int,
  Pointer<Uint8>,
  int,
);

typedef _HalftonePackBitsMsbC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Uint8,
  Pointer<NativePackedBitPlane>,
);
typedef _HalftonePackBitsMsbDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  int,
  Pointer<NativePackedBitPlane>,
);

typedef _HalftoneUnpackBitsMsbC = Int32 Function(
  Pointer<NativePackedBitPlane>,
  Uint32,
  Pointer<Uint8>,
  Size,
);
typedef _HalftoneUnpackBitsMsbDart = int Function(
  Pointer<NativePackedBitPlane>,
  int,
  Pointer<Uint8>,
  int,
);

// Print Compression Codecs (5)
const int COLOROCKET_JPEG_CHROMA_444 = 0;
const int COLOROCKET_JPEG_CHROMA_420 = 1;

typedef _CodecJpegEncodeRgbaC = Int32 Function(Pointer<Uint8>, Size, Uint32,
    Uint32, Uint8, Int32, Int32, Pointer<NativeColorocketBuffer>);
typedef _CodecJpegEncodeRgbaDart = int Function(Pointer<Uint8>, int, int, int,
    int, int, int, Pointer<NativeColorocketBuffer>);

typedef _CodecT82EncodeBandC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Uint32,
  Uint32,
  Uint32,
  Pointer<NativeColorocketBuffer>,
);
typedef _CodecT82EncodeBandDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  Pointer<NativeColorocketBuffer>,
);

typedef _CodecT82DecodeBandC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Uint32,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Size,
);
typedef _CodecT82DecodeBandDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
);

typedef _CodecLzo1xCompressC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Pointer<NativeColorocketBuffer>,
);
typedef _CodecLzo1xCompressDart = int Function(
  Pointer<Uint8>,
  int,
  Pointer<NativeColorocketBuffer>,
);

typedef _CodecLzo1xDecompressC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Size,
  Pointer<Uint8>,
  Size,
);
typedef _CodecLzo1xDecompressDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
);

// Sublimation Planes (5)
typedef _SublimEncodeYmcC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Size,
);
typedef _SublimEncodeYmcDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
);

typedef _SublimEncodeKPlaneC = Int32 Function(
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Pointer<NativeColorocketBuffer>,
);
typedef _SublimEncodeKPlaneDart = int Function(
  Pointer<Uint8>,
  int,
  int,
  Pointer<NativeColorocketBuffer>,
);

typedef _SublimEncodeOPlaneC = Int32 Function(
  Pointer<NativeRibbonPlaneSpec>,
  Pointer<NativeColorocketBuffer>,
);
typedef _SublimEncodeOPlaneDart = int Function(
  Pointer<NativeRibbonPlaneSpec>,
  Pointer<NativeColorocketBuffer>,
);

typedef _SublimEncodeSWPlaneC = Int32 Function(
  Pointer<Uint8>,
  Size,
  Pointer<NativeRibbonPlaneSpec>,
  Pointer<NativeColorocketBuffer>,
);
typedef _SublimEncodeSWPlaneDart = int Function(
  Pointer<Uint8>,
  int,
  Pointer<NativeRibbonPlaneSpec>,
  Pointer<NativeColorocketBuffer>,
);

// Proprietary Thermal rgb2cmy (13)
typedef _ThermalOptionsInitC = Void Function(Pointer<NativeThermalOptions>);
typedef _ThermalOptionsInitDart = void Function(Pointer<NativeThermalOptions>);

typedef _ThermalOptionsInitExC = Void Function(
  Pointer<NativeThermalOptions>,
  Size,
);
typedef _ThermalOptionsInitExDart = void Function(
  Pointer<NativeThermalOptions>,
  int,
);

typedef _ThermalCreateC = Pointer<NativeThermalEngine> Function(
  Pointer<NativeThermalOptions>,
);
typedef _ThermalCreateDart = Pointer<NativeThermalEngine> Function(
  Pointer<NativeThermalOptions>,
);

typedef _ThermalCreateExC = Int32 Function(
  Pointer<NativeThermalOptions>,
  Pointer<Void>,
  Size,
  Pointer<Void>,
  Size,
  Pointer<Pointer<NativeThermalEngine>>,
);
typedef _ThermalCreateExDart = int Function(
  Pointer<NativeThermalOptions>,
  Pointer<Void>,
  int,
  Pointer<Void>,
  int,
  Pointer<Pointer<NativeThermalEngine>>,
);

typedef _ThermalCreateWithBackendC = Int32 Function(
  Pointer<NativeThermalOptions>,
  Pointer<Void>,
  Size,
  Pointer<Void>,
  Size,
  Int32,
  Pointer<Pointer<NativeThermalEngine>>,
);
typedef _ThermalCreateWithBackendDart = int Function(
  Pointer<NativeThermalOptions>,
  Pointer<Void>,
  int,
  Pointer<Void>,
  int,
  int,
  Pointer<Pointer<NativeThermalEngine>>,
);

typedef _ThermalDestroyC = Void Function(Pointer<NativeThermalEngine>);
typedef _ThermalDestroyDart = void Function(Pointer<NativeThermalEngine>);

typedef _ThermalDescribeC = Pointer<Utf8> Function(
  Pointer<NativeThermalEngine>,
);
typedef _ThermalDescribeDart = Pointer<Utf8> Function(
  Pointer<NativeThermalEngine>,
);

typedef _ThermalNotesC = Pointer<Utf8> Function(Pointer<NativeThermalEngine>);
typedef _ThermalNotesDart = Pointer<Utf8> Function(
  Pointer<NativeThermalEngine>,
);

typedef _ThermalOutSizeC = Int32 Function(
  Pointer<NativeThermalEngine>,
  Int32,
  Int32,
  Pointer<Int32>,
  Pointer<Int32>,
);
typedef _ThermalOutSizeDart = int Function(
  Pointer<NativeThermalEngine>,
  int,
  int,
  Pointer<Int32>,
  Pointer<Int32>,
);

typedef _ThermalRunC = Int32 Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  Int32,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Int32>,
  Pointer<Int32>,
);
typedef _ThermalRunDart = int Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Int32>,
  Pointer<Int32>,
);

typedef _ThermalRunExC = Int32 Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  Int32,
  Int32,
  Size,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Int32>,
  Pointer<Int32>,
);
typedef _ThermalRunExDart = int Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Int32>,
  Pointer<Int32>,
);

typedef _ThermalPreviewC = Int32 Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  Int32,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Utf8>,
  Size,
);
typedef _ThermalPreviewDart = int Function(
  Pointer<NativeThermalEngine>,
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Utf8>,
  int,
);

typedef _ThermalConvertC = Int32 Function(
  Pointer<NativeThermalOptions>,
  Pointer<Uint8>,
  Int32,
  Int32,
  Pointer<Uint8>,
  Size,
  Pointer<Int32>,
  Pointer<Int32>,
);
typedef _ThermalConvertDart = int Function(
  Pointer<NativeThermalOptions>,
  Pointer<Uint8>,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Int32>,
  Pointer<Int32>,
);

/// Raw `dart:ffi` symbol bindings for all 42 C ABI exports in `colorocket.h`.
class ColorocketBindings {
  ColorocketBindings(this.library)
      : // Core / Memory (5)
        version = library.lookupFunction<_VersionC, _VersionDart>(
          'colorocket_version',
        ),
        lastError = library.lookupFunction<_LastErrorC, _LastErrorDart>(
          'colorocket_last_error',
        ),
        lastErrorCode =
            library.lookupFunction<_LastErrorCodeC, _LastErrorCodeDart>(
          'colorocket_last_error_code',
        ),
        moduleDir = library.lookupFunction<_ModuleDirC, _ModuleDirDart>(
          'colorocket_module_dir',
        ),
        bufferFree = library.lookupFunction<_BufferFreeC, _BufferFreeDart>(
          'colorocket_buffer_free',
        ),
        // General ICC (3)
        iccProbe = library.lookupFunction<_IccProbeC, _IccProbeDart>(
          'colorocket_icc_probe',
        ),
        iccTransformRgba =
            library.lookupFunction<_IccTransformRgbaC, _IccTransformRgbaDart>(
          'colorocket_icc_transform_rgba',
        ),
        iccCmyToSrgbPreview = library
            .lookupFunction<_IccCmyToSrgbPreviewC, _IccCmyToSrgbPreviewDart>(
          'colorocket_icc_cmy_to_srgb_preview',
        ),
        // General Image & Geometry (8)
        imgRgbaToRgbWhite =
            library.lookupFunction<_ImgRgbaToRgbWhiteC, _ImgRgbaToRgbWhiteDart>(
          'colorocket_img_rgba_to_rgb_white',
        ),
        imgRgbToCmykPlanes = library
            .lookupFunction<_ImgRgbToCmykPlanesC, _ImgRgbToCmykPlanesDart>(
          'colorocket_img_rgb_to_cmyk_planes',
        ),
        imgRgbToCmyPlanes =
            library.lookupFunction<_ImgRgbToCmyPlanesC, _ImgRgbToCmyPlanesDart>(
          'colorocket_img_rgb_to_cmy_planes',
        ),
        imgRgbToMonoDarkness = library
            .lookupFunction<_ImgRgbToMonoDarknessC, _ImgRgbToMonoDarknessDart>(
          'colorocket_img_rgb_to_mono_darkness',
        ),
        imgVerticalLineBeautify = library.lookupFunction<
            _ImgVerticalLineBeautifyC, _ImgVerticalLineBeautifyDart>(
          'colorocket_img_vertical_line_beautify',
        ),
        imgCanvasGeometry =
            library.lookupFunction<_ImgCanvasGeometryC, _ImgCanvasGeometryDart>(
          'colorocket_img_canvas_geometry',
        ),
        imgExifOrientation = library
            .lookupFunction<_ImgExifOrientationC, _ImgExifOrientationDart>(
          'colorocket_img_exif_orientation',
        ),
        imgApplyOrientation = library
            .lookupFunction<_ImgApplyOrientationC, _ImgApplyOrientationDart>(
          'colorocket_img_apply_orientation',
        ),
        // Halftoning & Bit Packing (4)
        halftoneDither =
            library.lookupFunction<_HalftoneDitherC, _HalftoneDitherDart>(
          'colorocket_halftone_dither',
        ),
        halftoneDitherStrip = library
            .lookupFunction<_HalftoneDitherStripC, _HalftoneDitherStripDart>(
          'colorocket_halftone_dither_strip',
        ),
        halftonePackBitsMsb = library
            .lookupFunction<_HalftonePackBitsMsbC, _HalftonePackBitsMsbDart>(
          'colorocket_halftone_pack_bits_msb',
        ),
        halftoneUnpackBitsMsb = library.lookupFunction<_HalftoneUnpackBitsMsbC,
            _HalftoneUnpackBitsMsbDart>(
          'colorocket_halftone_unpack_bits_msb',
        ),
        // Print Compression Codecs (4)
        codecT82EncodeBand = library
            .lookupFunction<_CodecT82EncodeBandC, _CodecT82EncodeBandDart>(
          'colorocket_codec_t82_encode_band',
        ),
        codecT82DecodeBand = library
            .lookupFunction<_CodecT82DecodeBandC, _CodecT82DecodeBandDart>(
          'colorocket_codec_t82_decode_band',
        ),
        codecLzo1xCompress = library
            .lookupFunction<_CodecLzo1xCompressC, _CodecLzo1xCompressDart>(
          'colorocket_codec_lzo1x_compress',
        ),
        codecLzo1xDecompress = library
            .lookupFunction<_CodecLzo1xDecompressC, _CodecLzo1xDecompressDart>(
          'colorocket_codec_lzo1x_decompress',
        ),
        // Sublimation Planes (5)
        sublimEncodeYmc =
            library.lookupFunction<_SublimEncodeYmcC, _SublimEncodeYmcDart>(
          'colorocket_sublim_encode_ymc',
        ),
        sublimEncodeKPlane = library
            .lookupFunction<_SublimEncodeKPlaneC, _SublimEncodeKPlaneDart>(
          'colorocket_sublim_encode_k_plane',
        ),
        sublimEncodeOPlane = library
            .lookupFunction<_SublimEncodeOPlaneC, _SublimEncodeOPlaneDart>(
          'colorocket_sublim_encode_o_plane',
        ),
        sublimEncodeSPlane = library
            .lookupFunction<_SublimEncodeSWPlaneC, _SublimEncodeSWPlaneDart>(
          'colorocket_sublim_encode_s_plane',
        ),
        sublimEncodeWPlane = library
            .lookupFunction<_SublimEncodeSWPlaneC, _SublimEncodeSWPlaneDart>(
          'colorocket_sublim_encode_w_plane',
        ),
        // Proprietary Thermal rgb2cmy (13)
        thermalOptionsInit = library
            .lookupFunction<_ThermalOptionsInitC, _ThermalOptionsInitDart>(
          'colorocket_thermal_options_init',
        ),
        thermalOptionsInitEx = library
            .lookupFunction<_ThermalOptionsInitExC, _ThermalOptionsInitExDart>(
          'colorocket_thermal_options_init_ex',
        ),
        thermalCreate =
            library.lookupFunction<_ThermalCreateC, _ThermalCreateDart>(
          'colorocket_thermal_create',
        ),
        thermalCreateEx =
            library.lookupFunction<_ThermalCreateExC, _ThermalCreateExDart>(
          'colorocket_thermal_create_ex',
        ),
        thermalCreateWithBackend = library.lookupFunction<
            _ThermalCreateWithBackendC, _ThermalCreateWithBackendDart>(
          'colorocket_thermal_create_with_backend',
        ),
        thermalDestroy =
            library.lookupFunction<_ThermalDestroyC, _ThermalDestroyDart>(
          'colorocket_thermal_destroy',
        ),
        thermalDestroyNative = library.lookup<NativeFunction<_ThermalDestroyC>>(
          'colorocket_thermal_destroy',
        ),
        thermalDescribe =
            library.lookupFunction<_ThermalDescribeC, _ThermalDescribeDart>(
          'colorocket_thermal_describe',
        ),
        thermalNotes =
            library.lookupFunction<_ThermalNotesC, _ThermalNotesDart>(
          'colorocket_thermal_notes',
        ),
        thermalOutSize =
            library.lookupFunction<_ThermalOutSizeC, _ThermalOutSizeDart>(
          'colorocket_thermal_out_size',
        ),
        thermalRun = library.lookupFunction<_ThermalRunC, _ThermalRunDart>(
          'colorocket_thermal_run',
        ),
        thermalRunEx =
            library.lookupFunction<_ThermalRunExC, _ThermalRunExDart>(
          'colorocket_thermal_run_ex',
        ),
        thermalPreview =
            library.lookupFunction<_ThermalPreviewC, _ThermalPreviewDart>(
          'colorocket_thermal_preview',
        ),
        thermalConvert =
            library.lookupFunction<_ThermalConvertC, _ThermalConvertDart>(
          'colorocket_thermal_convert',
        );

  final DynamicLibrary library;

  // Core / Memory
  final _VersionDart version;
  final _LastErrorDart lastError;
  final _LastErrorCodeDart lastErrorCode;
  final _ModuleDirDart moduleDir;
  final _BufferFreeDart bufferFree;

  // General ICC
  final _IccProbeDart iccProbe;
  final _IccTransformRgbaDart iccTransformRgba;
  final _IccCmyToSrgbPreviewDart iccCmyToSrgbPreview;

  // General Image & Geometry
  final _ImgRgbaToRgbWhiteDart imgRgbaToRgbWhite;
  final _ImgRgbToCmykPlanesDart imgRgbToCmykPlanes;
  final _ImgRgbToCmyPlanesDart imgRgbToCmyPlanes;
  final _ImgRgbToMonoDarknessDart imgRgbToMonoDarkness;
  final _ImgVerticalLineBeautifyDart imgVerticalLineBeautify;
  late final _ImgSharpenUsmRgbaDart imgSharpenUsmRgba =
      library.lookupFunction<_ImgSharpenUsmRgbaC, _ImgSharpenUsmRgbaDart>(
    'colorocket_img_sharpen_usm_rgba',
  );
  late final _ImgSharpenLaplacian4RgbaDart imgSharpenLaplacian4Rgba =
      library.lookupFunction<_ImgSharpenLaplacian4RgbaC,
          _ImgSharpenLaplacian4RgbaDart>(
    'colorocket_img_sharpen_laplacian4_rgba',
  );
  final _ImgCanvasGeometryDart imgCanvasGeometry;
  final _ImgExifOrientationDart imgExifOrientation;
  final _ImgApplyOrientationDart imgApplyOrientation;

  // Halftoning & Bit Packing
  final _HalftoneDitherDart halftoneDither;
  final _HalftoneDitherStripDart halftoneDitherStrip;
  final _HalftonePackBitsMsbDart halftonePackBitsMsb;
  final _HalftoneUnpackBitsMsbDart halftoneUnpackBitsMsb;

  // Print Compression Codecs
  late final _CodecJpegEncodeRgbaDart codecJpegEncodeRgba = library
      .lookupFunction<_CodecJpegEncodeRgbaC, _CodecJpegEncodeRgbaDart>(
          'colorocket_codec_jpeg_encode_rgba');
  final _CodecT82EncodeBandDart codecT82EncodeBand;
  final _CodecT82DecodeBandDart codecT82DecodeBand;
  final _CodecLzo1xCompressDart codecLzo1xCompress;
  final _CodecLzo1xDecompressDart codecLzo1xDecompress;

  // Sublimation Planes
  final _SublimEncodeYmcDart sublimEncodeYmc;
  final _SublimEncodeKPlaneDart sublimEncodeKPlane;
  final _SublimEncodeOPlaneDart sublimEncodeOPlane;
  final _SublimEncodeSWPlaneDart sublimEncodeSPlane;
  final _SublimEncodeSWPlaneDart sublimEncodeWPlane;

  // Proprietary Thermal rgb2cmy
  final _ThermalOptionsInitDart thermalOptionsInit;
  final _ThermalOptionsInitExDart thermalOptionsInitEx;
  final _ThermalCreateDart thermalCreate;
  final _ThermalCreateExDart thermalCreateEx;
  final _ThermalCreateWithBackendDart thermalCreateWithBackend;
  final _ThermalDestroyDart thermalDestroy;
  final Pointer<NativeFunction<_ThermalDestroyC>> thermalDestroyNative;
  final _ThermalDescribeDart thermalDescribe;
  final _ThermalNotesDart thermalNotes;
  final _ThermalOutSizeDart thermalOutSize;
  final _ThermalRunDart thermalRun;
  final _ThermalRunExDart thermalRunEx;
  final _ThermalPreviewDart thermalPreview;
  final _ThermalConvertDart thermalConvert;
}
