import 'dart:io';
import 'dart:typed_data';

import 'package:colorocket/colorocket.dart';
import 'package:crypto/crypto.dart';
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
    if (Platform.environment['COLOROCKET_TEST_ICC'] != null)
      Platform.environment['COLOROCKET_TEST_ICC']!,
    if (Platform.environment['COLOROCKET_TEST_PROFILE'] != null)
      Platform.environment['COLOROCKET_TEST_PROFILE']!,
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
  late Colorocket colorocket;

  setUpAll(() {
    colorocket = Colorocket.open();
  });

  group('Registry & Configuration', () {
    test('default registry, version, and variant resolution', () {
      expect(
        ColorocketRegistry.resolveRegistryUrl(),
        equals('https://github.com/prtmax/colorocket/releases/download'),
      );
      expect(
        ColorocketRegistry.resolveRegistryUrl(
          registry: 'https://mirror.example.com/colorocket/',
        ),
        equals('https://mirror.example.com/colorocket'),
      );
      expect(
        ColorocketRegistry.resolveRegistryUrl(
          environment: const {
            ColorocketRegistry.envRegistry: 'https://cn.mirror.dev/releases/',
          },
        ),
        equals('https://cn.mirror.dev/releases'),
      );
      expect(ColorocketRegistry.resolveVariant(), equals('moxcms'));
      expect(
          ColorocketRegistry.resolveVariant(variant: 'LCMS2'), equals('lcms2'));
      expect(
          ColorocketRegistry.resolveVariant(variant: 'dual'), equals('dual'));
      expect(
        () => ColorocketRegistry.resolveVariant(variant: 'unknown'),
        throwsArgumentError,
      );
    });

    test('downloadUrl, wasmUrl, and candidateLibraryPaths', () {
      expect(
        ColorocketRegistry.wasmUrl(
          registry: 'https://cdn.example.com/dl',
          version: 'v2.3.0',
        ),
        equals('https://cdn.example.com/dl/v2.3.0/colorocket_wasm.wasm'),
      );
      expect(
        ColorocketRegistry.releaseArchiveName(
          targetTriple: 'linux-x86_64',
          version: '2.3.0',
          variant: 'moxcms',
        ),
        equals('colorocket-v2.3.0-linux-x86_64-moxcms.tar.gz'),
      );
      expect(
        ColorocketRegistry.releaseArchiveName(
          targetTriple: 'windows-x86_64',
          version: '2.3.0',
          variant: 'dual',
        ),
        equals('colorocket-v2.3.0-windows-x86_64-dual.zip'),
      );

      final candidates = ColorocketRegistry.candidateLibraryPaths(
        operatingSystem: 'linux',
        libraryPath: '/explicit/libcolorocket.so',
        variant: 'lcms2',
        environment: const {
          ColorocketRegistry.envLibPath: '/env/libcolorocket.so',
          ColorocketRegistry.envLibDir: '/opt/colorocket/lib/',
        },
      );
      expect(
        candidates,
        equals([
          '/explicit/libcolorocket.so',
          '/env/libcolorocket.so',
          '/opt/colorocket/lib/lcms2/libcolorocket.so',
          '/opt/colorocket/lib/libcolorocket.so',
          'libcolorocket.so',
        ]),
      );
    });

    test('opened handle reports version 2.3.0 and moduleDir', () {
      expect(colorocket.version, equals('2.3.0'));
      expect(colorocket.moduleDir, isNotEmpty);
      expect(colorocket.config.version, equals('2.3.0'));
    });
  });

  group('color namespace (Sync & Async)', () {
    test(
        'cmyToSrgbPreviewSync and async fallback to 1-CMY when dstIcc is empty',
        () async {
      final c = Uint8List.fromList([0, 255, 100, 50]);
      final m = Uint8List.fromList([0, 0, 150, 200]);
      final y = Uint8List.fromList([255, 0, 50, 255]);

      final syncRes = colorocket.color.cmyToSrgbPreviewSync(
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );
      final asyncRes = await colorocket.color.cmyToSrgbPreview(
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );

      expect(syncRes.method, equals('1-CMY'));
      expect(
          syncRes.rgb,
          equals(Uint8List.fromList([
            255,
            255,
            0,
            0,
            255,
            255,
            155,
            105,
            205,
            205,
            55,
            0,
          ])));
      expect(asyncRes.method, equals(syncRes.method));
      expect(asyncRes.rgb, equals(syncRes.rgb));
    });

    test(
        'probeProfileSync and async reject corrupt ICC bytes with ColorocketException',
        () async {
      final badIcc = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      expect(
        () => colorocket.color.probeProfileSync(badIcc),
        throwsA(isA<ColorocketException>()),
      );
      await expectLater(
        colorocket.color.probeProfile(badIcc),
        throwsA(isA<ColorocketException>()),
      );
    });

    test('iccTransformRgbaSync and async validate invalid destination ICC',
        () async {
      final rgba = Uint8List.fromList([200, 100, 50, 180]);
      final badIcc = Uint8List.fromList([0, 1, 2, 3]);
      expect(
        () => colorocket.color.iccTransformRgbaSync(
          dstIcc: badIcc,
          rgbaIn: rgba,
          width: 1,
          height: 1,
        ),
        throwsA(isA<ColorocketException>()),
      );
      await expectLater(
        colorocket.color.iccTransformRgba(
          dstIcc: badIcc,
          rgbaIn: rgba,
          width: 1,
          height: 1,
        ),
        throwsA(isA<ColorocketException>()),
      );
    });

    test('probeProfile & cmyToSrgbPreview with real CMY device ICC profile',
        () async {
      final cmyIcc = _loadTestCmyIcc();
      if (cmyIcc == null) return;

      final infoSync = colorocket.color.probeProfileSync(cmyIcc);
      final infoAsync = await colorocket.color.probeProfile(cmyIcc);
      expect(infoSync.channels, equals(3));
      expect(infoSync.colorspace, isNotEmpty);
      expect(infoAsync.colorspace, equals(infoSync.colorspace));
      expect(infoAsync.deviceClass, equals(infoSync.deviceClass));

      final c = Uint8List.fromList([0, 128, 255, 64]);
      final m = Uint8List.fromList([0, 64, 128, 255]);
      final y = Uint8List.fromList([0, 255, 64, 128]);
      final prevSync = colorocket.color.cmyToSrgbPreviewSync(
        dstIcc: cmyIcc,
        c: c,
        m: m,
        y: y,
        width: 2,
        height: 2,
      );
      final prevAsync = await colorocket.color.cmyToSrgbPreview(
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

      final infoSync = colorocket.color.probeProfileSync(srgbIcc);
      final infoAsync = await colorocket.color.probeProfile(srgbIcc);
      expect(infoSync.channels, equals(3));
      expect(infoAsync.colorspace, equals(infoSync.colorspace));

      final rgba = Uint8List.fromList([255, 0, 0, 123, 0, 255, 0, 77]);
      final outSync = colorocket.color.iccTransformRgbaSync(
        srcIcc: srgbIcc,
        dstIcc: srgbIcc,
        rgbaIn: rgba,
        width: 2,
        height: 1,
      );
      final outAsync = await colorocket.color.iccTransformRgba(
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
      final syncRgb = colorocket.image.rgbaToRgbWhiteSync(rgba, 2);
      final asyncRgb = await colorocket.image.rgbaToRgbWhite(rgba, 2);
      expect(syncRgb, equals(Uint8List.fromList([255, 0, 0, 255, 255, 255])));
      expect(asyncRgb, equals(syncRgb));
    });

    test('rgbToCmykPlanesSync and async', () async {
      // Pure black (0,0,0), pure white (255,255,255), pure cyan (0,255,255), pure red (255,0,0)
      final rgb = Uint8List.fromList([
        0,
        0,
        0,
        255,
        255,
        255,
        0,
        255,
        255,
        255,
        0,
        0,
      ]);
      final syncPlanes = colorocket.image.rgbToCmykPlanesSync(rgb, 2, 2);
      final asyncPlanes = await colorocket.image.rgbToCmykPlanes(rgb, 2, 2);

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
      final syncPlanes = colorocket.image.rgbToCmyPlanesSync(rgb, 2, 1);
      final asyncPlanes = await colorocket.image.rgbToCmyPlanes(rgb, 2, 1);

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
      final syncMono = colorocket.image.rgbToMonoDarknessSync(rgb, 2, 1);
      final asyncMono = await colorocket.image.rgbToMonoDarkness(rgb, 2, 1);

      expect(syncMono, equals(Uint8List.fromList([255, 0])));
      expect(asyncMono, equals(syncMono));
    });

    test('sharpenLaplacian4Rgba matches the full reference impulse', () async {
      final input = Uint8List.fromList([
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
        200,
        100,
        50,
        77,
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
        ...Uint8List.fromList([100, 100, 100, 255]),
      ]);
      final syncOut = colorocket.image.sharpenLaplacian4RgbaSync(input, 3, 3);
      final asyncOut =
          await colorocket.image.sharpenLaplacian4Rgba(input, 3, 3);
      final expected = Uint8List.fromList([
        100,
        100,
        100,
        255,
        70,
        100,
        115,
        255,
        100,
        100,
        100,
        255,
        70,
        100,
        115,
        255,
        255,
        100,
        0,
        77,
        70,
        100,
        115,
        255,
        100,
        100,
        100,
        255,
        70,
        100,
        115,
        255,
        100,
        100,
        100,
        255,
      ]);
      expect(syncOut, equals(expected));
      expect(asyncOut, equals(expected));
    });

    test('USM sharpens edges in sync and async APIs and preserves alpha',
        () async {
      final input = Uint8List.fromList([
        80,
        80,
        80,
        10,
        80,
        80,
        80,
        20,
        160,
        160,
        160,
        30,
        80,
        80,
        80,
        40,
        80,
        80,
        80,
        50,
        160,
        160,
        160,
        60,
        80,
        80,
        80,
        70,
        80,
        80,
        80,
        80,
        160,
        160,
        160,
        90,
      ]);
      final syncOut = colorocket.image.sharpenUsmRgbaSync(input, 3, 3);
      final asyncOut = await colorocket.image.sharpenUsmRgba(input, 3, 3);
      expect(syncOut, isNot(equals(input)));
      expect(asyncOut, equals(syncOut));
      for (var index = 0; index < 9; index++) {
        expect(syncOut[index * 4 + 3], equals(input[index * 4 + 3]));
      }
    });

    test('sharpen APIs reject invalid lengths and async arguments', () async {
      expect(
        () => colorocket.image.sharpenLaplacian4RgbaSync(Uint8List(3), 1, 1),
        throwsA(isA<ColorocketException>()),
      );
      expect(
        () => colorocket.image.sharpenUsmRgbaSync(Uint8List(3), 1, 1),
        throwsA(isA<ColorocketException>()),
      );
      await expectLater(
        colorocket.image.sharpenLaplacian4Rgba(Uint8List(3), 1, 1),
        throwsA(isA<ColorocketException>()),
      );
      await expectLater(
        colorocket.image.sharpenUsmRgba(Uint8List(4), 1, 1, sigma: 0),
        throwsA(isA<ColorocketException>()),
      );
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

      final syncOut = colorocket.image.verticalLineBeautifySync(rgba, w, h);
      final asyncOut = await colorocket.image.verticalLineBeautify(rgba, w, h);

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
      final syncGeom = colorocket.image.computeCanvasGeometrySync(req);
      final asyncGeom = await colorocket.image.computeCanvasGeometry(req);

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
      final oriSync = colorocket.image.exifOrientationSync(tiff6);
      final oriAsync = await colorocket.image.exifOrientation(tiff6);
      expect(oriSync, equals(6));
      expect(oriAsync, equals(6));

      // 3x2 RGB8 image rotated 90 CW (orientation=6) -> 2x3
      final rgb = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
        18,
      ]);
      final rotSync = colorocket.image.applyOrientationSync(rgb, 3, 2, 6);
      final rotAsync = await colorocket.image.applyOrientation(rgb, 3, 2, 6);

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
        final syncOut = colorocket.halftone.ditherSync(
          algorithm: algo,
          input: gradient,
          width: w,
          height: h,
          channels: 1,
          threshold: 128,
        );
        final asyncOut = await colorocket.halftone.dither(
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

      final syncRes = colorocket.halftone.ditherStripSync(
        algorithm: DitherAlgorithm.floydSteinberg,
        input: strip,
        width: w,
        rows: rows,
        channels: 1,
        threshold: 128,
        rowOffset: 0,
        carryErrRow: carrySync,
      );
      final asyncRes = await colorocket.halftone.ditherStrip(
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

      final packedSync = colorocket.halftone.packBitsMsbSync(
        channelIn: binary,
        width: w,
        rows: rows,
        threshold: 128,
      );
      final packedAsync = await colorocket.halftone.packBitsMsb(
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

      final unpackedSync = colorocket.halftone.unpackBitsMsbSync(packedSync, w);
      final unpackedAsync =
          await colorocket.halftone.unpackBitsMsb(packedAsync, w);

      expect(unpackedSync, equals(binary));
      expect(unpackedAsync, equals(binary));
    });
  });

  group('codec namespace (Sync & Async)', () {
    test('JPEG matches the engine for both chroma and Huffman modes', () async {
      final rgba = Uint8List.fromList(
          List.generate(17 * 9 * 4, (index) => (index * 37) % 256));
      const hashes = {
        (JpegChromaSubsampling.yuv444, true):
            '27e8b9a168dd711d716bbbd6d3362179dc52a4423c730ca47845648f23ea776c',
        (JpegChromaSubsampling.yuv444, false):
            'ced69aeeb764b21fcc51a4e11825705b8615dd0dbfa2e22d2b86f14ac798afa5',
        (JpegChromaSubsampling.yuv420, true):
            '1be40d7851e9763b8feeafb16b13c74bce7bb625a16cf94867a05b1371735647',
        (JpegChromaSubsampling.yuv420, false):
            '0749de69a9d82f87ea497b3d55f328ab910fe72c86b5ed42e477b62c45d0e733',
      };
      final defaults = colorocket.codec.encodeJpegRgbaSync(
          rgba: rgba, width: 17, height: 9, quality: 90);
      expect(sha256.convert(defaults).toString(), hashes.values.first);
      for (final (chroma, optimize) in hashes.keys) {
        final sync = colorocket.codec.encodeJpegRgbaSync(
          rgba: rgba,
          width: 17,
          height: 9,
          quality: 90,
          chroma: chroma,
          optimizeHuffman: optimize,
        );
        final asyncBytes = await colorocket.codec.encodeJpegRgba(
          rgba: rgba,
          width: 17,
          height: 9,
          quality: 90,
          chroma: chroma,
          optimizeHuffman: optimize,
        );
        expect(sha256.convert(sync).toString(), hashes[(chroma, optimize)]);
        expect(asyncBytes, sync);
      }
    });

    test('JPEG rejects invalid inputs before integer narrowing', () async {
      final invalid = throwsA(isA<ColorocketException>()
          .having((error) => error.code, 'code', ColorocketErrorCode.arg));
      for (final (width, height, quality) in [
        (0, 1, 80), (1, 0, 80), (65536, 1, 80), (1, 65536, 80),
        (4294967297, 1, 80), (1, 1, 0), (1, 1, 101), (1, 1, 257), (2, 1, 80),
      ]) {
        expect(
            () => colorocket.codec.encodeJpegRgbaSync(
                rgba: Uint8List(4), width: width, height: height, quality: quality),
            invalid);
        await expectLater(
            colorocket.codec.encodeJpegRgba(
                rgba: Uint8List(4), width: width, height: height, quality: quality),
            invalid);
      }
    });

    test('T.82 (JBIG-1) encode/decode roundtrip (Sync & Async)', () async {
      const w = 64;
      const rows = 16;
      final gray = Uint8List.fromList(
        List<int>.generate(w * rows, (i) => ((i ~/ 8) + i) % 2 == 0 ? 255 : 0),
      );
      final plane = colorocket.halftone.packBitsMsbSync(
        channelIn: gray,
        width: w,
        rows: rows,
      );

      final encodedSync = colorocket.codec.t82EncodeBandSync(
        packedBits: plane.packedBits,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      final decodedSync = colorocket.codec.t82DecodeBandSync(
        jbigPayload: encodedSync,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      expect(encodedSync, isNotEmpty);
      expect(decodedSync, equals(plane.packedBits));

      final encodedAsync = await colorocket.codec.t82EncodeBand(
        packedBits: plane.packedBits,
        alignedWidth: plane.alignedWidth,
        rows: plane.rows,
      );
      final decodedAsync = await colorocket.codec.t82DecodeBand(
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

      final compSync = colorocket.codec.lzo1xCompressSync(payload);
      final decompSync = colorocket.codec.lzo1xDecompressSync(
        compSync,
        payload.length,
      );
      expect(compSync.length, lessThan(payload.length));
      expect(decompSync, equals(payload));

      final compAsync = await colorocket.codec.lzo1xCompress(payload);
      final decompAsync = await colorocket.codec.lzo1xDecompress(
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
        List<int>.generate(
            w * h * 4, (i) => (i % 4 == 3) ? 255 : (i * 19) & 0xFF),
      );

      final syncYmc = colorocket.sublimation.encodeYmcSync(rgba, w, h);
      final asyncYmc = await colorocket.sublimation.encodeYmc(rgba, w, h);

      expect(syncYmc.y.length, equals(w * h));
      expect(syncYmc.m.length, equals(w * h));
      expect(syncYmc.c.length, equals(w * h));
      expect(asyncYmc.y, equals(syncYmc.y));
      expect(asyncYmc.m, equals(syncYmc.m));
      expect(asyncYmc.c, equals(syncYmc.c));
    });

    test(
        'encodeKPlane, encodeOPlane, encodeSPlane, encodeWPlane (Sync & Async)',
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

      final kSync = colorocket.sublimation.encodeKPlaneSync(gray, w, h);
      final kAsync = await colorocket.sublimation.encodeKPlane(gray, w, h);
      expect(kSync, isNotEmpty);
      expect(kAsync, equals(kSync));

      final oSync = colorocket.sublimation.encodeOPlaneSync(spec);
      final oAsync = await colorocket.sublimation.encodeOPlane(spec);
      expect(oSync, isNotEmpty);
      expect(oAsync, equals(oSync));

      final sSync = colorocket.sublimation.encodeSPlaneSync(gray, spec);
      final sAsync = await colorocket.sublimation.encodeSPlane(gray, spec);
      expect(sSync, isNotEmpty);
      expect(sAsync, equals(sSync));

      final wSync = colorocket.sublimation.encodeWPlaneSync(gray, spec);
      final wAsync = await colorocket.sublimation.encodeWPlane(gray, spec);
      expect(wSync, isNotEmpty);
      expect(wAsync, equals(wSync));
    });
  });

  group('thermal namespace (Sync & Async)', () {
    test('memory LUT overrides file and survives input mutation', () {
      final lut = Uint8List.fromList('12 34 56\n12 34 56\n'.codeUnits);
      final engine = colorocket.thermal.createEngine(
        options: const ThermalOptions(
          fitEnabled: false,
          lutFile: 'does-not-exist',
          thermal: [
            ThermalChannelParams(enabled: false),
            ThermalChannelParams(enabled: false),
            ThermalChannelParams(enabled: false),
          ],
        ),
        dstIcc: _loadTestCmyIcc()!,
        lutBytes: lut,
        lutLabel: '校准',
      );
      addTearDown(engine.dispose);
      lut.fillRange(0, lut.length, 0);
      expect(engine.describe(), contains('校准'));
      expect(engine.runSync(Uint8List(3), 1, 1).planes, [56, 34, 12]);
    });

    test('rejects NUL in LUT labels before native creation', () {
      expect(
        () => colorocket.thermal.createEngine(
          dstIcc: _loadTestCmyIcc()!,
          lutBytes: Uint8List.fromList('0\n255'.codeUnits),
          lutLabel: 'A\u0000B',
        ),
        throwsA(isA<ColorocketException>().having(
          (e) => e.code,
          'code',
          ColorocketErrorCode.config,
        )),
      );
    });

    test('invalid memory LUT returns a configuration error', () {
      expect(
        () => colorocket.thermal.createEngine(
          dstIcc: _loadTestCmyIcc()!,
          lutBytes: Uint8List.fromList([0xff]),
        ),
        throwsA(isA<ColorocketException>().having(
          (e) => e.code,
          'code',
          ColorocketErrorCode.config,
        )),
      );
    });

    test('createEngine, outSize, run, runEx, preview, describe, notes, dispose',
        () async {
      final dstIcc = _loadTestCmyIcc();
      expect(
        dstIcc,
        isNotNull,
        reason: 'Test CMY ICC profile is required for thermal engine test',
      );

      final engine = colorocket.thermal.createEngine(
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
