import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'backend.dart';
import 'registry.dart';
import 'types.dart';

@JS('globalThis.colorocketWasm')
external JSObject? get _globalColorocketWasm;

T _wrapWasm<T>(T Function() fn) {
  try {
    return fn();
  } on ColorocketException {
    rethrow;
  } catch (e) {
    final message = e.toString();
    // wasm-bindgen throws ColorfulError's Display string.
    final code = message.startsWith('configuration error:')
        ? ColorocketErrorCode.config
        : ColorocketErrorCode.run;
    throw ColorocketException(code, message);
  }
}

Uint8List _callUint8List(JSObject wasm, String method, List<JSAny?> args) {
  final result = wasm.callMethodVarArgs<JSUint8Array>(method.toJS, args);
  return result.toDart;
}

class WebColorocketBackend implements ColorocketBackend {
  WebColorocketBackend({required this.config, required JSObject wasm})
      : _wasm = wasm;

  @override
  final ColorocketConfig config;
  final JSObject _wasm;

  @override
  String version() => _wrapWasm(
        () => _wasm.callMethod<JSString>('version'.toJS).toDart,
      );

  @override
  String moduleDir() => config.wasmUrl ?? '';

  // ---- color ----
  @override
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
      _wrapWasm(
        () => _callUint8List(_wasm, 'iccTransformRgba', <JSAny?>[
          (srcIcc ?? Uint8List(0)).toJS,
          dstIcc.toJS,
          rgbaIn.toJS,
          width.toJS,
          height.toJS,
          intent.value.toJS,
          bpc.toJS,
        ]),
      );

  @override
  Future<Uint8List> iccTransformRgba({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  }) async =>
      iccTransformRgbaSync(
        srcIcc: srcIcc,
        dstIcc: dstIcc,
        rgbaIn: rgbaIn,
        width: width,
        height: height,
        intent: intent,
        bpc: bpc,
        backend: backend,
      );

  @override
  PreviewResult cmyToSrgbPreviewSync({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _wrapWasm(() {
        final rgb = _callUint8List(_wasm, 'iccCmyToSrgbPreview', <JSAny?>[
          (dstIcc ?? Uint8List(0)).toJS,
          c.toJS,
          m.toJS,
          y.toJS,
          width.toJS,
          height.toJS,
        ]);
        return PreviewResult(
          rgb: rgb,
          width: width,
          height: height,
          method: (dstIcc == null || dstIcc.isEmpty) ? '1-CMY' : 'icc-reverse',
        );
      });

  @override
  Future<PreviewResult> cmyToSrgbPreview({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) async =>
      cmyToSrgbPreviewSync(
        dstIcc: dstIcc,
        c: c,
        m: m,
        y: y,
        width: width,
        height: height,
        backend: backend,
      );

  @override
  ProfileInfo probeProfileSync(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    if (iccData.length < 128) {
      throw const ColorocketException(
        ColorocketErrorCode.config,
        'ICC profile header must be at least 128 bytes',
      );
    }
    String readTag(int offset) =>
        ascii.decode(iccData.sublist(offset, offset + 4)).trim();
    final deviceClass = readTag(12);
    final colorspace = readTag(16);
    final pcs = readTag(20);
    final channels = switch (colorspace) {
      'CMYK' => 4,
      'GRAY' => 1,
      _ => 3,
    };
    return ProfileInfo(
      colorspace: colorspace,
      deviceClass: deviceClass,
      pcs: pcs,
      description: '',
      channels: channels,
    );
  }

  @override
  Future<ProfileInfo> probeProfile(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) async =>
      probeProfileSync(iccData, backend: backend);

  // ---- image ----
  @override
  Uint8List rgbaToRgbWhiteSync(Uint8List rgbaIn, int pixelCount) => _wrapWasm(
        () => _callUint8List(_wasm, 'rgbaToRgbWhite', <JSAny?>[
          rgbaIn.toJS,
          pixelCount.toJS,
        ]),
      );

  @override
  Future<Uint8List> rgbaToRgbWhite(Uint8List rgbaIn, int pixelCount) async =>
      rgbaToRgbWhiteSync(rgbaIn, pixelCount);

  @override
  CmykPlanes rgbToCmykPlanesSync(Uint8List rgbIn, int width, int height) =>
      _wrapWasm(() {
        final flat = _callUint8List(_wasm, 'rgbToCmykPlanes', <JSAny?>[
          rgbIn.toJS,
          width.toJS,
          height.toJS,
        ]);
        final n = width * height;
        return CmykPlanes(
          c: Uint8List.fromList(flat.sublist(0, n)),
          m: Uint8List.fromList(flat.sublist(n, n * 2)),
          y: Uint8List.fromList(flat.sublist(n * 2, n * 3)),
          k: Uint8List.fromList(flat.sublist(n * 3, n * 4)),
          width: width,
          height: height,
        );
      });

  @override
  Future<CmykPlanes> rgbToCmykPlanes(
    Uint8List rgbIn,
    int width,
    int height,
  ) async =>
      rgbToCmykPlanesSync(rgbIn, width, height);

  @override
  CmyPlanes rgbToCmyPlanesSync(Uint8List rgbIn, int width, int height) =>
      _wrapWasm(() {
        final flat = _callUint8List(_wasm, 'rgbToCmyPlanes', <JSAny?>[
          rgbIn.toJS,
          width.toJS,
          height.toJS,
        ]);
        final n = width * height;
        return CmyPlanes(
          c: Uint8List.fromList(flat.sublist(0, n)),
          m: Uint8List.fromList(flat.sublist(n, n * 2)),
          y: Uint8List.fromList(flat.sublist(n * 2, n * 3)),
          width: width,
          height: height,
        );
      });

  @override
  Future<CmyPlanes> rgbToCmyPlanes(
    Uint8List rgbIn,
    int width,
    int height,
  ) async =>
      rgbToCmyPlanesSync(rgbIn, width, height);

  @override
  Uint8List rgbToMonoDarknessSync(Uint8List rgbIn, int width, int height) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'rgbToMonoDarkness', <JSAny?>[
          rgbIn.toJS,
          width.toJS,
          height.toJS,
        ]),
      );

  @override
  Future<Uint8List> rgbToMonoDarkness(
    Uint8List rgbIn,
    int width,
    int height,
  ) async =>
      rgbToMonoDarknessSync(rgbIn, width, height);

  @override
  Uint8List verticalLineBeautifySync(Uint8List rgbaIn, int width, int height) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'verticalLineBeautify', <JSAny?>[
          rgbaIn.toJS,
          width.toJS,
          height.toJS,
        ]),
      );

  @override
  Future<Uint8List> verticalLineBeautify(
    Uint8List rgbaIn,
    int width,
    int height,
  ) async =>
      verticalLineBeautifySync(rgbaIn, width, height);

  @override
  Uint8List sharpenUsmRgbaSync(Uint8List rgbaIn, int width, int height,
          {double amount = 1.2,
          double sigma = 1.2,
          int radius = 0,
          int threshold = 2}) =>
      _wrapWasm(() => _callUint8List(_wasm, 'sharpenUsmRgba', <JSAny?>[
            rgbaIn.toJS,
            width.toJS,
            height.toJS,
            amount.toJS,
            sigma.toJS,
            radius.toJS,
            threshold.toJS,
          ]));

  @override
  Future<Uint8List> sharpenUsmRgba(Uint8List rgbaIn, int width, int height,
      {double amount = 1.2,
      double sigma = 1.2,
      int radius = 0,
      int threshold = 2}) async =>
      sharpenUsmRgbaSync(rgbaIn, width, height,
          amount: amount,
          sigma: sigma,
          radius: radius,
          threshold: threshold);

  @override
  Uint8List sharpenLaplacian4RgbaSync(Uint8List rgbaIn, int width, int height,
          {int centerQ15 = 72094, int neighborQ15 = -9831}) =>
      _wrapWasm(
          () => _callUint8List(_wasm, 'sharpenLaplacian4Rgba', <JSAny?>[
                rgbaIn.toJS,
                width.toJS,
                height.toJS,
                centerQ15.toJS,
                neighborQ15.toJS,
              ]));

  @override
  Future<Uint8List> sharpenLaplacian4Rgba(
      Uint8List rgbaIn, int width, int height,
      {int centerQ15 = 72094, int neighborQ15 = -9831}) async =>
      sharpenLaplacian4RgbaSync(rgbaIn, width, height,
          centerQ15: centerQ15, neighborQ15: neighborQ15);

  @override
  CanvasGeometry computeCanvasGeometrySync(CanvasGeometryRequest request) =>
      _wrapWasm(() {
        final reqJson = jsonEncode(request.toJson());
        final resJson = _wasm
            .callMethodVarArgs<JSString>(
              'computeCanvasGeometry'.toJS,
              <JSAny?>[reqJson.toJS],
            )
            .toDart;
        return CanvasGeometry.fromJson(
          jsonDecode(resJson) as Map<String, dynamic>,
        );
      });

  @override
  Future<CanvasGeometry> computeCanvasGeometry(
    CanvasGeometryRequest request,
  ) async =>
      computeCanvasGeometrySync(request);

  @override
  int exifOrientationSync(Uint8List encodedBytes) =>
      throw UnsupportedError('exifOrientation is not exported by colorocket_wasm');

  @override
  Future<int> exifOrientation(Uint8List encodedBytes) async =>
      exifOrientationSync(encodedBytes);

  @override
  OrientedImage applyOrientationSync(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) =>
      throw UnsupportedError('applyOrientation is not exported by colorocket_wasm');

  @override
  Future<OrientedImage> applyOrientation(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) async =>
      applyOrientationSync(rgb, width, height, orientation);

  // ---- halftone ----
  @override
  Uint8List ditherSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'dither', <JSAny?>[
          algorithm.value.toJS,
          input.toJS,
          width.toJS,
          height.toJS,
          channels.toJS,
          threshold.toJS,
        ]),
      );

  @override
  Future<Uint8List> dither({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) async =>
      ditherSync(
        algorithm: algorithm,
        input: input,
        width: width,
        height: height,
        channels: channels,
        threshold: threshold,
      );

  @override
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
      _wrapWasm(() {
        final jsCarry = (carryErrRow ?? Int32List(0)).toJS;
        final out = _callUint8List(_wasm, 'ditherStrip', <JSAny?>[
          algorithm.value.toJS,
          input.toJS,
          width.toJS,
          rows.toJS,
          hasNextRow.toJS,
          channels.toJS,
          threshold.toJS,
          rowOffset.toJS,
          jsCarry,
        ]);
        Int32List? updatedCarry;
        if (carryErrRow != null && carryErrRow.isNotEmpty) {
          updatedCarry = jsCarry.toDart;
          carryErrRow.setAll(0, updatedCarry);
        }
        return DitherStripResult(data: out, carryErrRow: updatedCarry);
      });

  @override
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
  }) async =>
      ditherStripSync(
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

  @override
  PackedBitPlane packBitsMsbSync({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) =>
      _wrapWasm(() {
        final p = _wasm.callMethodVarArgs<JSObject>('packBitsMsb'.toJS, <JSAny?>[
          channelIn.toJS,
          width.toJS,
          rows.toJS,
          threshold.toJS,
        ]);
        final packedBits = p.getProperty<JSUint8Array>('packed_bits'.toJS).toDart;
        final alignedWidth = p.getProperty<JSNumber>('aligned_width'.toJS).toDartInt;
        final stride = p.getProperty<JSNumber>('stride'.toJS).toDartInt;
        final outRows = p.getProperty<JSNumber>('rows'.toJS).toDartInt;
        final dotCount = p.getProperty<JSNumber>('dot_count'.toJS).toDartInt;
        return PackedBitPlane(
          packedBits: packedBits,
          alignedWidth: alignedWidth,
          stride: stride,
          rows: outRows,
          dotCount: dotCount,
        );
      });

  @override
  Future<PackedBitPlane> packBitsMsb({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) async =>
      packBitsMsbSync(
        channelIn: channelIn,
        width: width,
        rows: rows,
        threshold: threshold,
      );

  @override
  Uint8List unpackBitsMsbSync(PackedBitPlane plane, int width) => _wrapWasm(
        () => _callUint8List(_wasm, 'unpackBitsMsb', <JSAny?>[
          plane.packedBits.toJS,
          plane.alignedWidth.toJS,
          plane.stride.toJS,
          plane.rows.toJS,
          width.toJS,
        ]),
      );

  @override
  Future<Uint8List> unpackBitsMsb(PackedBitPlane plane, int width) async =>
      unpackBitsMsbSync(plane, width);

  // ---- codec ----
  @override
  Uint8List encodeJpegRgbaSync(Uint8List rgba, int width, int height,
          int quality, JpegChromaSubsampling chroma, bool optimizeHuffman) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'encodeJpegRgba', <JSAny?>[
          rgba.toJS,
          width.toJS,
          height.toJS,
          quality.toJS,
          chroma.value.toJS,
          optimizeHuffman.toJS,
        ]),
      );

  @override
  Future<Uint8List> encodeJpegRgba(Uint8List rgba, int width, int height,
          int quality, JpegChromaSubsampling chroma, bool optimizeHuffman) async =>
      encodeJpegRgbaSync(rgba, width, height, quality, chroma, optimizeHuffman);

  @override
  Uint8List t82EncodeBandSync({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 't82EncodeBand', <JSAny?>[
          packedBits.toJS,
          alignedWidth.toJS,
          rows.toJS,
          options.toJS,
        ]),
      );

  @override
  Future<Uint8List> t82EncodeBand({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) async =>
      t82EncodeBandSync(
        packedBits: packedBits,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  @override
  Uint8List t82DecodeBandSync({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 't82DecodeBand', <JSAny?>[
          jbigPayload.toJS,
          alignedWidth.toJS,
          rows.toJS,
          options.toJS,
        ]),
      );

  @override
  Future<Uint8List> t82DecodeBand({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) async =>
      t82DecodeBandSync(
        jbigPayload: jbigPayload,
        alignedWidth: alignedWidth,
        rows: rows,
        options: options,
      );

  @override
  Uint8List lzo1xCompressSync(Uint8List input) => _wrapWasm(
        () => _callUint8List(_wasm, 'lzo1xCompress', <JSAny?>[input.toJS]),
      );

  @override
  Future<Uint8List> lzo1xCompress(Uint8List input) async =>
      lzo1xCompressSync(input);

  @override
  Uint8List lzo1xDecompressSync(Uint8List input, int expectedLength) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'lzo1xDecompress', <JSAny?>[
          input.toJS,
          expectedLength.toJS,
        ]),
      );

  @override
  Future<Uint8List> lzo1xDecompress(Uint8List input, int expectedLength) async =>
      lzo1xDecompressSync(input, expectedLength);

  // ---- sublimation ----
  @override
  YmcPlanes encodeYmcSync(Uint8List rgba, int width, int height) =>
      _wrapWasm(() {
        final flat = _callUint8List(_wasm, 'sublimationEncodeYmc', <JSAny?>[
          rgba.toJS,
          width.toJS,
          height.toJS,
        ]);
        final n = width * height;
        return YmcPlanes(
          y: Uint8List.fromList(flat.sublist(0, n)),
          m: Uint8List.fromList(flat.sublist(n, n * 2)),
          c: Uint8List.fromList(flat.sublist(n * 2, n * 3)),
          width: width,
          height: height,
        );
      });

  @override
  Future<YmcPlanes> encodeYmc(Uint8List rgba, int width, int height) async =>
      encodeYmcSync(rgba, width, height);

  @override
  Uint8List encodeKPlaneSync(Uint8List gray, int width, int height) =>
      _wrapWasm(
        () => _callUint8List(_wasm, 'sublimationEncodeKPlane', <JSAny?>[
          gray.toJS,
          width.toJS,
          height.toJS,
        ]),
      );

  @override
  Future<Uint8List> encodeKPlane(
    Uint8List gray,
    int width,
    int height,
  ) async =>
      encodeKPlaneSync(gray, width, height);

  @override
  Uint8List encodeOPlaneSync(RibbonPlaneSpec spec) => _wrapWasm(
        () => _callUint8List(_wasm, 'sublimationEncodeOPlane', <JSAny?>[
          spec.printSide.toJS,
          spec.width.toJS,
          spec.height.toJS,
          spec.ribbonType.toJS,
          spec.printMode.toJS,
          spec.halfOffset.toJS,
        ]),
      );

  @override
  Future<Uint8List> encodeOPlane(RibbonPlaneSpec spec) async =>
      encodeOPlaneSync(spec);

  @override
  Uint8List encodeSPlaneSync(Uint8List gray, RibbonPlaneSpec spec) => _wrapWasm(
        () => _callUint8List(_wasm, 'sublimationEncodeSPlane', <JSAny?>[
          gray.toJS,
          spec.printSide.toJS,
          spec.width.toJS,
          spec.height.toJS,
          spec.ribbonType.toJS,
          spec.printMode.toJS,
          spec.halfOffset.toJS,
        ]),
      );

  @override
  Future<Uint8List> encodeSPlane(Uint8List gray, RibbonPlaneSpec spec) async =>
      encodeSPlaneSync(gray, spec);

  @override
  Uint8List encodeWPlaneSync(Uint8List gray, RibbonPlaneSpec spec) => _wrapWasm(
        () => _callUint8List(_wasm, 'sublimationEncodeWPlane', <JSAny?>[
          gray.toJS,
          spec.printSide.toJS,
          spec.width.toJS,
          spec.height.toJS,
          spec.ribbonType.toJS,
          spec.printMode.toJS,
          spec.halfOffset.toJS,
        ]),
      );

  @override
  Future<Uint8List> encodeWPlane(Uint8List gray, RibbonPlaneSpec spec) async =>
      encodeWPlaneSync(gray, spec);

  // ---- thermal ----
  @override
  ColorocketThermalEngineBackend createThermalEngine({
    ThermalOptions? options,
    Uint8List? srcIcc,
    Uint8List? dstIcc,
    Uint8List? lutBytes,
    String? lutLabel,
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    return WebThermalEngineBackend(
      wasm: _wasm,
      options: options,
      dstIcc: dstIcc ?? Uint8List(0),
      srcIcc: srcIcc ?? Uint8List(0),
      lutBytes: lutBytes ?? Uint8List(0),
      lutLabel: lutLabel ?? 'memory',
    );
  }
}

class WebThermalEngineBackend implements ColorocketThermalEngineBackend {
  WebThermalEngineBackend({
    required JSObject wasm,
    required ThermalOptions? options,
    required Uint8List dstIcc,
    required Uint8List srcIcc,
    required Uint8List lutBytes,
    required String lutLabel,
  })  : _wasm = wasm,
        _options = options,
        _dstIcc = Uint8List.fromList(dstIcc),
        _srcIcc = Uint8List.fromList(srcIcc),
        _lutBytes = Uint8List.fromList(lutBytes),
        _lutLabel = lutLabel,
        _optionsJson =
            options == null ? '' : jsonEncode(options.toWasmJson());

  final JSObject _wasm;
  final ThermalOptions? _options;
  final Uint8List _dstIcc;
  final Uint8List _srcIcc;
  final Uint8List _lutBytes;
  final String _lutLabel;
  final String _optionsJson;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  void _checkAlive() {
    if (_disposed) {
      throw StateError('ColorocketThermalEngine has already been disposed');
    }
  }

  @override
  ThermalSize outSize(int inWidth, int inHeight) {
    _checkAlive();
    final fitEnabled = _options?.fitEnabled ?? true;
    if (fitEnabled) {
      return ThermalSize(
        width: _options?.frameWidth ?? 640,
        height: _options?.frameHeight ?? 1024,
      );
    }
    return ThermalSize(width: inWidth, height: inHeight);
  }

  @override
  ThermalOutput runSync(Uint8List rgb, int width, int height) => runExSync(
        pixels: rgb,
        width: width,
        height: height,
        stride: 0,
        format: PixelFormat.rgb8,
      );

  @override
  Future<ThermalOutput> run(Uint8List rgb, int width, int height) async =>
      runSync(rgb, width, height);

  @override
  ThermalOutput runExSync({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) {
    _checkAlive();
    return _wrapWasm(() {
      final size = outSize(width, height);
      final planes = _callUint8List(_wasm, 'thermalConvertCalibrated', <JSAny?>[
        pixels.toJS,
        width.toJS,
        height.toJS,
        stride.toJS,
        format.value.toJS,
        _dstIcc.toJS,
        _optionsJson.toJS,
        _srcIcc.toJS,
        _lutBytes.toJS,
        _lutLabel.toJS,
      ]);
      return ThermalOutput(
        planes: planes,
        width: size.width,
        height: size.height,
      );
    });
  }

  @override
  Future<ThermalOutput> runEx({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) async =>
      runExSync(
        pixels: pixels,
        width: width,
        height: height,
        stride: stride,
        format: format,
      );

  @override
  PreviewResult previewSync(ThermalOutput output) {
    _checkAlive();
    return _wrapWasm(() {
      final order = _options?.channelOrder ?? const <int>[2, 1, 0];
      final planes = List<Uint8List>.filled(3, Uint8List(0));
      for (var i = 0; i < 3; i++) {
        planes[order[i]] = output.plane(i);
      }
      final rgb = _callUint8List(_wasm, 'iccCmyToSrgbPreview', <JSAny?>[
        _dstIcc.toJS,
        planes[0].toJS,
        planes[1].toJS,
        planes[2].toJS,
        output.width.toJS,
        output.height.toJS,
      ]);
      return PreviewResult(
        rgb: rgb,
        width: output.width,
        height: output.height,
        method: _dstIcc.isEmpty ? '1-CMY' : 'icc-reverse',
      );
    });
  }

  @override
  Future<PreviewResult> preview(ThermalOutput output) async =>
      previewSync(output);

  @override
  String describe() {
    _checkAlive();
    return 'ColorocketThermalEngine(wasm/moxcms, options=$_optionsJson)';
  }

  @override
  String notes() {
    _checkAlive();
    return '';
  }

  @override
  void dispose() {
    _disposed = true;
  }
}

ColorocketBackend openBackend({
  String? registry,
  String? variant,
  String? version,
  String? libraryPath,
  String? wasmUrl,
  Object? wasmModule,
}) {
  final resolvedRegistry = ColorocketRegistry.resolveRegistryUrl(
    registry: registry,
  );
  final resolvedVersion = ColorocketRegistry.normalizeVersion(version);
  final resolvedVariant = ColorocketRegistry.resolveVariant(
    variant: variant ?? 'moxcms',
  );
  final resolvedWasmUrl = wasmUrl ??
      ColorocketRegistry.wasmUrl(
        registry: resolvedRegistry,
        version: resolvedVersion,
      );

  final module = (wasmModule as JSObject?) ?? _globalColorocketWasm;
  if (module == null) {
    throw ColorocketException(
      ColorocketErrorCode.config,
      'colorocket_wasm.wasm is not initialized. Load $resolvedWasmUrl via '
      'wasm-bindgen and expose it on globalThis.colorocketWasm or pass wasmModule '
      'to Colorocket.open().',
    );
  }

  return WebColorocketBackend(
    config: ColorocketConfig(
      registry: resolvedRegistry,
      version: resolvedVersion,
      variant: resolvedVariant,
      wasmUrl: resolvedWasmUrl,
    ),
    wasm: module,
  );
}
