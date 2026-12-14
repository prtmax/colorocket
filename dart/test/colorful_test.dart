import 'dart:io';
import 'dart:typed_data';

import 'package:colorful/colorful.dart';
import 'package:test/test.dart';

/// Builds a minimal little-endian TIFF buffer containing an EXIF Orientation tag.
Uint8List _makeMinimalTiffWithOrientation(int orientation) {
  final bd = ByteData(32);
  // TIFF header: "II" (little-endian), magic 42, IFD0 offset = 8
  bd.setUint8(0, 0x49); // 'I'
  bd.setUint8(1, 0x49); // 'I'
  bd.setUint16(2, 42, Endian.little);
  bd.setUint32(4, 8, Endian.little);
  // IFD0 at offset 8: 1 entry
  bd.setUint16(8, 1, Endian.little);
  // Entry: Tag 0x0112 (Orientation), Type 3 (SHORT), Count 1, Value = orientation
  bd.setUint16(10, 0x0112, Endian.little);
  bd.setUint16(12, 3, Endian.little);
  bd.setUint32(14, 1, Endian.little);
  bd.setUint16(18, orientation, Endian.little);
  bd.setUint16(20, 0, Endian.little);
  // Next IFD offset = 0
  bd.setUint32(22, 0, Endian.little);
  return bd.buffer.asUint8List();
}

Uint8List? _loadTestCmyIcc() {
  final candidates = <String>[
    if (Platform.environment['COLORFUL_TEST_ICC'] != null)
      Platform.environment['COLORFUL_TEST_ICC']!,
    if (Platform.environment['COLORFUL_TEST_PROFILE'] != null)
      Platform.environment['COLORFUL_TEST_PROFILE']!,
  ];
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      return f.readAsBytesSync();
    }
  }
  return null;
}

void main() {
  late Colorful colorful;

  setUpAll(() {
    colorful = Colorful.open();
  });

  group('Registry & Configuration', () {
    test('default registry, version, and variant resolution', () {
      expect(
        ColorfulRegistry.resolveRegistryUrl(),
        equals('https://github.com/prtmax/colorful/releases/download'),
      );
      expect(
        ColorfulRegistry.resolveRegistryUrl(
          registry: 'https://mirror.example.com/colorful/',
        ),
        equals('https://mirror.example.com/colorful'),
      );
      expect(
        ColorfulRegistry.resolveRegistryUrl(
          environment: const {
            ColorfulRegistry.envRegistry: 'https://cn.mirror.dev/releases/',
          },
        ),
        equals('https://cn.mirror.dev/releases'),
      );
      expect(ColorfulRegistry.resolveVariant(), equals('moxcms'));
      expect(ColorfulRegistry.resolveVariant(variant: 'LCMS2'), equals('lcms2'));
      expect(ColorfulRegistry.resolveVariant(variant: 'dual'), equals('dual'));
      expect(
        () => ColorfulRegistry.resolveVariant(variant: 'unknown'),
        throwsArgumentError,
      );
    });

    test('downloadUrl, wasmUrl, and candidateLibraryPaths', () {
      expect(
        ColorfulRegistry.wasmUrl(
          registry: 'https://cdn.example.com/dl',
          version: 'v2.0.0',
        ),
        equals('https://cdn.example.com/dl/v2.0.0/colorful_wasm.wasm'),
      );
      expect(
        ColorfulRegistry.releaseArchiveName(
          targetTriple: 'linux-x86_64',
          version: '2.0.0',
          variant: 'moxcms',
        ),
        equals('colorful-v2.0.0-linux-x86_64-moxcms.tar.gz'),
      );
      expect(
        ColorfulRegistry.releaseArchiveName(
          targetTriple: 'windows-x86_64',
          version: '2.0.0',
          variant: 'dual',
        ),
        equals('colorful-v2.0.0-windows-x86_64-dual.zip'),
      );

      final candidates = ColorfulRegistry.candidateLibraryPaths(
        operatingSystem: 'linux',
        libraryPath: '/explicit/libcolorful.so',
        variant: 'lcms2',
        environment: const {
          ColorfulRegistry.envLibPath: '/env/libcolorful.so',
          ColorfulRegistry.envLibDir: '/opt/colorful/lib/',
        },
      );
      expect(
        candidates,
        equals([
          '/explicit/libcolorful.so',
          '/env/libcolorful.so',
          '/opt/colorful/lib/lcms2/libcolorful.so',
          '/opt/colorful/lib/libcolorful.so',
          'libcolorful.so',
        ]),
      );
    });

    test('opened handle reports version 2.0.0 and moduleDir', () {
      expect(colorful.version, equals('2.0.0'));
      expect(colorful.moduleDir, isNotEmpty);
      expect(colorful.config.version, equals('2.0.0'));
    });
  });

  group('color namespace (Sync & Async)', () {
    test('cmyToSrgbPreviewSync and async fallback to 1-CMY when dstIcc is empty',
        () async {
      final c = Uint8List.fromList([0, 255, 100, 50]);
      final m = Uint8List.fromList([0, 0, 150, 200]);
      final y = Uint8List.fromList([255, 0, 50, 255]);

      final syncRes = colorful.color.cmyToSrgbPreviewSync(
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );
      final asyncRes = await colorful.color.cmyToSrgbPreview(
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );

      expect(syncRes.method, equals('1-CMY'));
      expect(syncRes.rgb, equals(Uint8List.fromList([
        255, 255, 0,
        0, 255, 255,
        155, 105, 205,
        205, 55, 0,
      ])));
      expect(asyncRes.method, equals(syncRes.method));
      expect(asyncRes.rgb, equals(syncRes.rgb));
    });

    test('probeProfileSync and async reject corrupt ICC bytes with ColorfulException',
        () async {
      final badIcc = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      expect(
        () => colorful.color.probeProfileSync(badIcc),
        throwsA(isA<ColorfulException>()),
      );
      await expectLater(
        colorful.color.probeProfile(badIcc),
        throwsA(isA<ColorfulException>()),
      );
    });

    test('iccTransformRgbaSync and async validate invalid destination ICC',
        () async {
      final rgba = Uint8List.fromList([200, 100, 50, 180]);
      final badIcc = Uint8List.fromList([0, 1, 2, 3]);
      expect(
        () => colorful.color.iccTransformRgbaSync(
          dstIcc: badIcc,
          rgbaIn: rgba,
          width: 1,
          height: 1,
        ),
        throwsA(isA<ColorfulException>()),
      );
      await expectLater(
        colorful.color.iccTransformRgba(
          dstIcc: badIcc,
          rgbaIn: rgba,
          width: 1,
          height: 1,
        ),
        throwsA(isA<ColorfulException>()),
      );
    });

    test('probeProfile & cmyToSrgbPreview with real CMY device ICC profile',
        () async {
      final cmyIcc = _loadTestCmyIcc();
      if (cmyIcc == null) return;

      final infoSync = colorful.color.probeProfileSync(cmyIcc);
      final infoAsync = await colorful.color.probeProfile(cmyIcc);
      expect(infoSync.channels, equals(3));
      expect(infoSync.colorspace, isNotEmpty);
      expect(infoAsync.colorspace, equals(infoSync.colorspace));
      expect(infoAsync.deviceClass, equals(infoSync.deviceClass));

      final c = Uint8List.fromList([0, 128, 255, 64]);
      final m = Uint8List.fromList([0, 64, 128, 255]);
      final y = Uint8List.fromList([0, 255, 64, 128]);
      final prevSync = colorful.color.cmyToSrgbPreviewSync(
        dstIcc: cmyIcc,
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );
      final prevAsync = await colorful.color.cmyToSrgbPreview(
        dstIcc: cmyIcc,
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );
      expect(prevSync.rgb.length, equals(2 * 2 * 3));
      expect(prevSync.method, isNotEmpty);
      expect(prevAsync.rgb, equals(prevSync.rgb));
      expect(prevAsync.method, equals(prevSync.method));
    });

    test('probeProfile & iccTransformRgba with system ICC profile if present',
        () async {
      const candidateProfiles = [
        '/usr/share/color/icc/colord/sRGB.icc',
        '/usr/share/color/icc/ghostscript/srgb.icc',
      ];
      Uint8List? srgbIcc;
      for (final p in candidateProfiles) {
        final f = File(p);
        if (f.existsSync()) {
          srgbIcc = f.readAsBytesSync();
          break;
        }
      }
      if (srgbIcc == null) return;

      final infoSync = colorful.color.probeProfileSync(srgbIcc);
      final infoAsync = await colorful.color.probeProfile(srgbIcc);
      expect(infoSync.channels, equals(3));
      expect(infoAsync.colorspace, equals(infoSync.colorspace));

      final rgba = Uint8List.fromList([255, 0, 0, 123, 0, 255, 0, 77]);
      final outSync = colorful.color.iccTransformRgbaSync(
        srcIcc: srgbIcc,
        dstIcc: srgbIcc,
        rgbaIn: rgba,
        width: 2,
        height: 1,
      );
      final outAsync = await colorful.color.iccTransformRgba(
        srcIcc: srgbIcc,
        dstIcc: srgbIcc,
        rgbaIn: rgba,
        width: 2,
        height: 1,
      );
      expect(outSync.length, equals(rgba.length));
      // Alpha preserved byte-for-byte
      expect(outSync[3], equals(123));
      expect(outSync[7], equals(77));
      expect(outAsync, equals(outSync));
    });
  });

  group('image namespace (Sync & Async)', () {
    test('rgbaToRgbWhiteSync and async', () async {
      // Pixel 0: opaque red; Pixel 1: fully transparent black -> white
      final rgba = Uint8List.fromList([255, 0, 0, 255, 0, 0, 0, 0]);
      final syncRgb = colorful.image.rgbaToRgbWhiteSync(rgba, 2);
      final asyncRgb = await colorful.image.rgbaToRgbWhite(rgba, 2);
      expect(syncRgb, equals(Uint8List.fromList([255, 0, 0, 255, 255, 255])));
      expect(asyncRgb, equals(syncRgb));
    });

    test('rgbToCmykPlanesSync and async', () async {
      // Pure black (0,0,0), pure white (255,255,255), pure cyan (0,255,255), pure red (255,0,0)
      final rgb = Uint8List.fromList([
        0, 0, 0,
        255, 255, 255,
        0, 255, 255,
        255, 0, 0,
      ]);
      final syncPlanes = colorful.image.rgbToCmykPlanesSync(rgb, 2, 2);
      final asyncPlanes = await colorful.image.rgbToCmykPlanes(rgb, 2, 2);

      expect(syncPlanes.k[0], equals(255));
      expect(syncPlanes.c[1], equals(0));
      expect(syncPlanes.k[1], equals(0));
      expect(syncPlanes.c[2], equals(255));
      expect(syncPlanes.m[3], equals(255));
      expect(syncPlanes.y[3], equals(255));

      expect(asyncPlanes.c, equals(syncPlanes.c));
      expect(asyncPlanes.m, equals(syncPlanes.m));
      expect(asyncPlanes.y, equals(syncPlanes.y));
      expect(asyncPlanes.k, equals(syncPlanes.k));
    });

    test('rgbToCmyPlanesSync and async', () async {
      final rgb = Uint8List.fromList([255, 0, 128, 10, 20, 30]);
      final syncPlanes = colorful.image.rgbToCmyPlanesSync(rgb, 2, 1);
      final asyncPlanes = await colorful.image.rgbToCmyPlanes(rgb, 2, 1);

      // rgb_to_cmy_planes applies cross-channel chroma compensation:
      // For (255, 0, 128): c=0, m=223, y=127
      // For (10, 20, 30): c=244, y=225
      expect(syncPlanes.c, equals(Uint8List.fromList([0, 244])));
      expect(syncPlanes.m[0], equals(223));
      expect(syncPlanes.y[1], equals(225));
      expect(asyncPlanes.c, equals(syncPlanes.c));
      expect(asyncPlanes.m, equals(syncPlanes.m));
      expect(asyncPlanes.y, equals(syncPlanes.y));
    });

    test('rgbToMonoDarknessSync and async', () async {
      // Black -> 255 darkness, White -> 0 darkness
      final rgb = Uint8List.fromList([0, 0, 0, 255, 255, 255]);
      final syncMono = colorful.image.rgbToMonoDarknessSync(rgb, 2, 1);
      final asyncMono = await colorful.image.rgbToMonoDarkness(rgb, 2, 1);

      expect(syncMono, equals(Uint8List.fromList([255, 0])));
      expect(asyncMono, equals(syncMono));
    });

    test('verticalLineBeautifySync and async', () async {
      // 5x3 white image with a 1-px vertical black line at x=2
      const w = 5;
      const h = 3;
      final rgba = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 255);
      for (var y = 0; y < h; y++) {
        final idx = (y * w + 2) * 4;
        rgba[idx] = 0;
        rgba[idx + 1] = 0;
        rgba[idx + 2] = 0;
        rgba[idx + 3] = 255;
      }

      final syncOut = colorful.image.verticalLineBeautifySync(rgba, w, h);
      final asyncOut = await colorful.image.verticalLineBeautify(rgba, w, h);

      expect(syncOut.length, equals(rgba.length));
      expect(asyncOut, equals(syncOut));
    });

    test('computeCanvasGeometrySync and async (1-up and 4-up)', () async {
      const req = CanvasGeometryRequest(
        paperWidthMm: 100.0,
        paperHeightMm: 150.0,
        dpiX: 300,
        dpiY: 300,
        borderless: false,
        nup: 4,
      );
      final syncGeom = colorful.image.computeCanvasGeometrySync(req);
      final asyncGeom = await colorful.image.computeCanvasGeometry(req);

      expect(syncGeom.pageWidthPx, greaterThan(0));
      expect(syncGeom.pageHeightPx, greaterThan(0));
      expect(syncGeom.alignedWidthPx % 8, equals(0));
      expect(syncGeom.nupSlots, equals(4));
      expect(syncGeom.slotRects.length, equals(4));
      expect(syncGeom.printableRect.width, greaterThan(0));

      expect(asyncGeom.pageWidthPx, equals(syncGeom.pageWidthPx));
      expect(asyncGeom.pageHeightPx, equals(syncGeom.pageHeightPx));
      expect(asyncGeom.alignedWidthPx, equals(syncGeom.alignedWidthPx));
      expect(asyncGeom.printableRect, equals(syncGeom.printableRect));
      expect(asyncGeom.slotRects, equals(syncGeom.slotRects));
    });

    test('exifOrientationSync/async and applyOrientationSync/async', () async {
      final tiff6 = _makeMinimalTiffWithOrientation(6);
      final oriSync = colorful.image.exifOrientationSync(tiff6);
      final oriAsync = await colorful.image.exifOrientation(tiff6);
      expect(oriSync, equals(6));
      expect(oriAsync, equals(6));

      // 3x2 RGB8 image rotated 90 CW (orientation=6) -> 2x3
      final rgb = Uint8List.fromList([
        1, 2, 3, 4, 5, 6, 7, 8, 9,
        10, 11, 12, 13, 14, 15, 16, 17, 18,
      ]);
      final rotSync = colorful.image.applyOrientationSync(rgb, 3, 2, 6);
      final rotAsync = await colorful.image.applyOrientation(rgb, 3, 2, 6);

      expect(rotSync.width, equals(2));
      expect(rotSync.height, equals(3));
      expect(rotSync.rgb.length, equals(rgb.length));
      expect(rotAsync.width, equals(rotSync.width));
      expect(rotAsync.height, equals(rotSync.height));
      expect(rotAsync.rgb, equals(rotSync.rgb));
    });
  });

  group('halftone namespace (Sync & Async)', () {
    test('ditherSync and async across algorithms', () async {
      const w = 16;
      const h = 16;
      final gradient = Uint8List.fromList(
        List<int>.generate(w * h, (i) => (i * 255) ~/ (w * h - 1)),
      );

      for (final algo in [
        DitherAlgorithm.threshold,
        DitherAlgorithm.floydSteinberg,
        DitherAlgorithm.bayer8x8Inkjet,
        DitherAlgorithm.bayer8x8Sublimation,
        DitherAlgorithm.textLineEnhance,
      ]) {
        final syncOut = colorful.halftone.ditherSync(
          algorithm: algo,
          input: gradient,
          width: w,
          height: h,
          channels: 1,
          threshold: 128,
        );
        final asyncOut = await colorful.halftone.dither(
          algorithm: algo,
          input: gradient,
          width: w,
          height: h,
          channels: 1,
          threshold: 128,
        );
        expect(syncOut.length, equals(w * h));
        expect(syncOut.every((v) => v == 0 || v == 255), isTrue);
        expect(asyncOut, equals(syncOut));
      }
    });

    test('ditherStripSync and async with carry error row', () async {
      const w = 16;
      const rows = 4;
      final strip = Uint8List.fromList(List<int>.filled(w * rows, 128));
      final carrySync = Int32List(w);
      final carryAsync = Int32List(w);

      final syncRes = colorful.halftone.ditherStripSync(
        algorithm: DitherAlgorithm.floydSteinberg,
        input: strip,
        width: w,
        rows: rows,
        channels: 1,
        threshold: 128,
        rowOffset: 0,
        carryErrRow: carrySync,
      );
      final asyncRes = await colorful.halftone.ditherStrip(
        algorithm: DitherAlgorithm.floydSteinberg,
        input: strip,
        width: w,
        rows: rows,
        channels: 1,
        threshold: 128,
        rowOffset: 0,
        carryErrRow: carryAsync,
      );

      expect(syncRes.data.length, equals(w * rows));
      expect(asyncRes.data, equals(syncRes.data));
      expect(carryAsync, equals(carrySync));
    });

    test('packBitsMsb and unpackBitsMsb roundtrip (Sync & Async)', () async {
      const w = 13; // non-multiple of 8 to test alignment padding
      const rows = 4;
      final binary = Uint8List.fromList(
        List<int>.generate(w * rows, (i) => (i % 3 == 0) ? 255 : 0),
      );

      final packedSync = colorful.halftone.packBitsMsbSync(
        channelIn: binary,
        width: w,
        rows: rows,
        threshold: 128,
      );
      final packedAsync = await colorful.halftone.packBitsMsb(
        channelIn: binary,
        width: w,
        rows: rows,
        threshold: 128,
      );

      expect(packedSync.alignedWidth, greaterThanOrEqualTo(w));
      expect(packedSync.alignedWidth % 8, equals(0));
      expect(packedSync.rows, equals(rows));
      expect(packedSync.dotCount, equals(binary.where((v) => v == 255).length));
      expect(packedAsync.packedBits, equals(packedSync.packedBits));

      final unpackedSync = colorful.halftone.unpackBitsMsbSync(packedSync, w);
      final unpackedAsync = await colorful.halftone.unpackBitsMsb(packedAsync, w);

      expect(unpackedSync, equals(binary));
      expect(unpackedAsync, equals(binary));
    });
  });

  group('codec namespace (Sync & Async)', () {
    test('T.82 (JBIG-1) encode/decode roundtrip (Sync & Async)', () async {
      const w = 64;
      const rows = 16;
      final gray = Uint8List.fromList(
        List<int>.generate(w * rows, (i) => ((i ~/ 8) + i) % 2 == 0 ? 255 : 0),
      );
      final plane = colorful.halftone.packBitsMsbSync(
        channelIn: gray,
        width: w,
        rows: rows,
      );

      final encodedSync = colorful.codec.t82EncodeBandSync(
        packedBits: plane.packedBits,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      final decodedSync = colorful.codec.t82DecodeBandSync(
        jbigPayload: encodedSync,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      expect(encodedSync, isNotEmpty);
      expect(decodedSync, equals(plane.packedBits));

      final encodedAsync = await colorful.codec.t82EncodeBand(
        packedBits: plane.packedBits,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      final decodedAsync = await colorful.codec.t82DecodeBand(
        jbigPayload: encodedAsync,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      expect(encodedAsync, equals(encodedSync));
      expect(decodedAsync, equals(plane.packedBits));
    });

    test('LZO1X compress/decompress roundtrip (Sync & Async)', () async {
      final payload = Uint8List.fromList(
        List<int>.generate(4096, (i) => (i % 17 == 0) ? (i & 0xFF) : 0xAA),
      );

      final compSync = colorful.codec.lzo1xCompressSync(payload);
      final decompSync = colorful.codec.lzo1xDecompressSync(
        compSync,
        payload.length,
      );
      expect(compSync.length, lessThan(payload.length));
      expect(decompSync, equals(payload));

      final compAsync = await colorful.codec.lzo1xCompress(payload);
      final decompAsync = await colorful.codec.lzo1xDecompress(
        compAsync,
        payload.length,
      );
      expect(compAsync, equals(compSync));
      expect(decompAsync, equals(payload));
    });
  });

  group('sublimation namespace (Sync & Async)', () {
    test('encodeYmcSync and async', () async {
      const w = 4;
      const h = 3;
      final rgba = Uint8List.fromList(
        List<int>.generate(w * h * 4, (i) => (i % 4 == 3) ? 255 : (i * 19) & 0xFF),
      );

      final syncYmc = colorful.sublimation.encodeYmcSync(rgba, w, h);
      final asyncYmc = await colorful.sublimation.encodeYmc(rgba, w, h);

      expect(syncYmc.y.length, equals(w * h));
      expect(syncYmc.m.length, equals(w * h));
      expect(syncYmc.c.length, equals(w * h));
      expect(asyncYmc.y, equals(syncYmc.y));
      expect(asyncYmc.m, equals(syncYmc.m));
      expect(asyncYmc.c, equals(syncYmc.c));
    });

    test('encodeKPlane, encodeOPlane, encodeSPlane, encodeWPlane (Sync & Async)',
        () async {
      const w = 16;
      const h = 8;
      final gray = Uint8List.fromList(
        List<int>.generate(w * h, (i) => (i % 2 == 0) ? 200 : 20),
      );
      const spec = RibbonPlaneSpec(
        printSide: 0,
        width: w,
        height: h,
        ribbonType: 0,
        printMode: 0,
        halfOffset: 0,
      );

      final kSync = colorful.sublimation.encodeKPlaneSync(gray, w, h);
      final kAsync = await colorful.sublimation.encodeKPlane(gray, w, h);
      expect(kSync, isNotEmpty);
      expect(kAsync, equals(kSync));

      final oSync = colorful.sublimation.encodeOPlaneSync(spec);
      final oAsync = await colorful.sublimation.encodeOPlane(spec);
      expect(oSync, isNotEmpty);
      expect(oAsync, equals(oSync));

      final sSync = colorful.sublimation.encodeSPlaneSync(gray, spec);
      final sAsync = await colorful.sublimation.encodeSPlane(gray, spec);
      expect(sSync, isNotEmpty);
      expect(sAsync, equals(sSync));

      final wSync = colorful.sublimation.encodeWPlaneSync(gray, spec);
      final wAsync = await colorful.sublimation.encodeWPlane(gray, spec);
      expect(wSync, isNotEmpty);
      expect(wAsync, equals(wSync));
    });
  });

  group('thermal namespace (Sync & Async)', () {
    test('createEngine, outSize, run, runEx, preview, describe, notes, dispose',
        () async {
      final dstIcc = _loadTestCmyIcc();
      expect(
        dstIcc,
        isNotNull,
        reason: 'Test CMY ICC profile is required for thermal engine test',
      );

      final engine = colorful.thermal.createEngine(
        options: const ThermalOptions(
          fitEnabled: false,
          sharpenEnabled: false,
          lutEnabled: true,
        ),
        dstIcc: dstIcc,
      );

      try {
        expect(engine.isDisposed, isFalse);
        expect(engine.describe(), isNotEmpty);

        const w = 8;
        const h = 6;
        final size = engine.outSize(w, h);
        expect(size, equals(const ThermalSize(width: w, height: h)));

        final rgb = Uint8List.fromList(
          List<int>.generate(w * h * 3, (i) => (i * 23) & 0xFF),
        );
        final outSync = engine.runSync(rgb, w, h);
        final outAsync = await engine.run(rgb, w, h);

        expect(outSync.width, equals(w));
        expect(outSync.height, equals(h));
        expect(outSync.planes.length, equals(w * h * 3));
        expect(outSync.plane(0).length, equals(w * h));
        expect(outAsync.planes, equals(outSync.planes));
        expect(engine.notes(), isA<String>());

        // runEx with RGBA8
        final rgba = Uint8List(w * h * 4);
        for (var i = 0; i < w * h; i++) {
          rgba[i * 4] = rgb[i * 3];
          rgba[i * 4 + 1] = rgb[i * 3 + 1];
          rgba[i * 4 + 2] = rgb[i * 3 + 2];
          rgba[i * 4 + 3] = 255;
        }
        final exSync = engine.runExSync(
          pixels: rgba,
          width: w,
          height: h,
          format: PixelFormat.rgba8,
        );
        final exAsync = await engine.runEx(
          pixels: rgba,
          width: w,
          height: h,
          format: PixelFormat.rgba8,
        );
        expect(exSync.planes, equals(outSync.planes));
        expect(exAsync.planes, equals(outSync.planes));

        // preview (Sync & Async)
        final prevSync = engine.previewSync(outSync);
        final prevAsync = await engine.preview(outAsync);
        expect(prevSync.width, equals(w));
        expect(prevSync.height, equals(h));
        expect(prevSync.rgb.length, equals(w * h * 3));
        expect(prevSync.method, isNotEmpty);
        expect(prevAsync.rgb, equals(prevSync.rgb));
        expect(prevAsync.method, equals(prevSync.method));
      } finally {
        engine.dispose();
      }

      expect(engine.isDisposed, isTrue);
      expect(() => engine.outSize(4, 4), throwsStateError);
      // Idempotent double-dispose
      engine.dispose();
    });
  });
}
