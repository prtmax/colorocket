import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:code_assets/code_assets.dart';
import 'package:colorocket/src/hook/resolver.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Uint8List _buildTarGz(String entryPath, Uint8List payload) {
  final archive = Archive()
    ..addFile(ArchiveFile(entryPath, payload.length, payload));
  final tarBytes = TarEncoder().encode(archive);
  return Uint8List.fromList(GZipEncoder().encode(tarBytes));
}

Uint8List _buildZip(String entryPath, Uint8List payload) {
  final archive = Archive()
    ..addFile(ArchiveFile(entryPath, payload.length, payload));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String _sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

void main() {
  group('ColorocketTargetSpec', () {
    test('maps Linux, Windows, Android, macOS, and iOS targets', () {
      final linuxX64 =
          ColorocketTargetSpec.forTarget(OS.linux, Architecture.x64)!;
      expect(
        linuxX64.archiveName(version: '2.3.1', variant: 'moxcms'),
        equals('colorocket-v2.3.1-linux-x86_64-moxcms.tar.gz'),
      );
      expect(
        linuxX64.archiveName(version: '2.3.1', variant: 'lcms2'),
        equals('colorocket-v2.3.1-linux-x86_64-lcms2.tar.gz'),
      );
      expect(
        linuxX64.archiveName(version: '2.3.1', variant: 'dual'),
        equals('colorocket-v2.3.1-linux-x86_64-dual.tar.gz'),
      );

      final winX64 =
          ColorocketTargetSpec.forTarget(OS.windows, Architecture.x64)!;
      expect(
        winX64.archiveName(version: '2.3.1', variant: 'moxcms'),
        equals('colorocket-v2.3.1-windows-x86_64-moxcms.zip'),
      );
      final winX86 =
          ColorocketTargetSpec.forTarget(OS.windows, Architecture.ia32)!;
      expect(
        winX86.archiveName(version: '2.3.1', variant: 'dual'),
        equals('colorocket-v2.3.1-windows-x86-dual.zip'),
      );

      final androidArm64 =
          ColorocketTargetSpec.forTarget(OS.android, Architecture.arm64)!;
      expect(
        androidArm64.archiveName(version: '2.3.1', variant: 'moxcms'),
        equals('colorocket-v2.3.1-android-arm64-v8a-moxcms.tar.gz'),
      );

      final macArm64 =
          ColorocketTargetSpec.forTarget(OS.macOS, Architecture.arm64)!;
      expect(
        macArm64.archiveName(version: '2.3.1', variant: 'moxcms'),
        equals('colorocket-v2.3.1-macos-universal-moxcms.tar.gz'),
      );

      final iosDevice = ColorocketTargetSpec.forTarget(
        OS.iOS,
        Architecture.arm64,
        iosSdk: IOSSdk.iPhoneOS,
      )!;
      expect(iosDevice.isXcframework, isTrue);
      expect(iosDevice.appleSdk, equals('iphoneos'));
      expect(iosDevice.appleSlice, equals('ios-arm64'));
      expect(
        iosDevice.archiveName(version: '2.3.1', variant: 'moxcms'),
        equals('Colorocket.xcframework.zip'),
      );
      expect(
        iosDevice.archiveName(version: '2.3.1', variant: 'lcms2'),
        equals('Colorocket-lcms2.xcframework.zip'),
      );
      expect(
        iosDevice.archiveName(version: '2.3.1', variant: 'dual'),
        equals('Colorocket-dual.xcframework.zip'),
      );

      final iosSim = ColorocketTargetSpec.forTarget(
        OS.iOS,
        Architecture.x64,
        iosSdk: IOSSdk.iPhoneSimulator,
      )!;
      expect(iosSim.appleSdk, equals('iphonesimulator'));
      expect(iosSim.appleSlice, equals('ios-arm64_x86_64-simulator'));
    });
  });

  group('ColorocketNativeResolver with mock HttpServer', () {
    late HttpServer server;
    late Directory tempDir;
    late Map<String, Uint8List> routes;
    late int requestCount;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('colorocket_hook_test_');
      routes = <String, Uint8List>{};
      requestCount = 0;

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest req) async {
        requestCount++;
        final data = routes[req.uri.path];
        if (data == null) {
          req.response
            ..statusCode = HttpStatus.notFound
            ..write('Not found: ${req.uri.path}');
          await req.response.close();
          return;
        }
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentLength = data.length
          ..add(data);
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    String serverBaseUrl() => 'http://127.0.0.1:${server.port}';

    test('downloads, verifies SHA256SUMS, caches, and hits cache offline',
        () async {
      final payload = Uint8List.fromList(utf8.encode('FAKE_ELF_MOXCMS_V2'));
      const asset = 'colorocket-v2.3.1-linux-x86_64-moxcms.tar.gz';
      final tarGz = _buildTarGz('lib/libcolorocket.so', payload);
      final hash = _sha256Hex(tarGz);

      routes['/v2.3.1/$asset'] = tarGz;
      routes['/v2.3.1/SHA256SUMS'] =
          Uint8List.fromList(utf8.encode('$hash  $asset\n'));

      final cacheDir = p.join(tempDir.path, 'cache');
      final target = ColorocketTargetSpec.forTarget(OS.linux, Architecture.x64)!;
      final resolver = ColorocketNativeResolver(
        environment: <String, String>{
          'COLOROCKET_REGISTRY': serverBaseUrl(),
          'COLOROCKET_CACHE_DIR': cacheDir,
        },
      );

      final first = await resolver.resolve(target: target);
      expect(first.file.existsSync(), isTrue);
      expect(await first.file.readAsBytes(), equals(payload));
      expect(first.isStaticArchive, isFalse);
      expect(requestCount, equals(2)); // SHA256SUMS + archive

      // Second resolve must hit the local verified cache with ZERO HTTP calls.
      final second = await resolver.resolve(target: target);
      expect(second.file.path, equals(first.file.path));
      expect(requestCount, equals(2));

      // Offline mode also succeeds when cache is warm.
      final offlineResolver = ColorocketNativeResolver(
        environment: <String, String>{
          'COLOROCKET_REGISTRY': serverBaseUrl(),
          'COLOROCKET_CACHE_DIR': cacheDir,
          'COLOROCKET_OFFLINE': '1',
        },
      );
      final third = await offlineResolver.resolve(target: target);
      expect(third.file.path, equals(first.file.path));
      expect(requestCount, equals(2));
    });

    test('rejects tampered archive hash with ChecksumMismatchException',
        () async {
      final payload = Uint8List.fromList(utf8.encode('TAMPERED_BINARY'));
      const asset = 'colorocket-v2.3.1-linux-x86_64-moxcms.tar.gz';
      final tarGz = _buildTarGz('lib/libcolorocket.so', payload);
      final wrongHash = '0' * 64;

      routes['/v2.3.1/$asset'] = tarGz;
      routes['/v2.3.1/SHA256SUMS'] =
          Uint8List.fromList(utf8.encode('$wrongHash  $asset\n'));

      final target = ColorocketTargetSpec.forTarget(OS.linux, Architecture.x64)!;
      final resolver = ColorocketNativeResolver(
        environment: <String, String>{
          'COLOROCKET_REGISTRY': serverBaseUrl(),
          'COLOROCKET_CACHE_DIR': p.join(tempDir.path, 'cache_tampered'),
        },
      );

      await expectLater(
        resolver.resolve(target: target),
        throwsA(isA<ChecksumMismatchException>()),
      );
    });

    test('supports COLOROCKET_VARIANT switching and distinct cache isolation',
        () async {
      final moxPayload = Uint8List.fromList(utf8.encode('BIN_MOXCMS'));
      final lcmsPayload = Uint8List.fromList(utf8.encode('BIN_LCMS2'));
      final dualPayload = Uint8List.fromList(utf8.encode('BIN_DUAL'));

      const aMox = 'colorocket-v2.3.1-windows-x86_64-moxcms.zip';
      const aLcms = 'colorocket-v2.3.1-windows-x86_64-lcms2.zip';
      const aDual = 'colorocket-v2.3.1-windows-x86_64-dual.zip';

      final zMox = _buildZip('bin/colorocket.dll', moxPayload);
      final zLcms = _buildZip('bin/colorocket.dll', lcmsPayload);
      final zDual = _buildZip('bin/colorocket.dll', dualPayload);

      routes['/v2.3.1/$aMox'] = zMox;
      routes['/v2.3.1/$aLcms'] = zLcms;
      routes['/v2.3.1/$aDual'] = zDual;
      routes['/v2.3.1/SHA256SUMS'] = Uint8List.fromList(utf8.encode(
        '${_sha256Hex(zMox)}  $aMox\n'
        '${_sha256Hex(zLcms)}  $aLcms\n'
        '${_sha256Hex(zDual)}  $aDual\n',
      ));

      final cacheDir = p.join(tempDir.path, 'cache_variants');
      final target =
          ColorocketTargetSpec.forTarget(OS.windows, Architecture.x64)!;

      final rMox = await ColorocketNativeResolver(environment: <String, String>{
        'COLOROCKET_REGISTRY': serverBaseUrl(),
        'COLOROCKET_CACHE_DIR': cacheDir,
        'COLOROCKET_VARIANT': 'moxcms',
      }).resolve(target: target);

      final rLcms = await ColorocketNativeResolver(environment: <String, String>{
        'COLOROCKET_REGISTRY': serverBaseUrl(),
        'COLOROCKET_CACHE_DIR': cacheDir,
        'COLOROCKET_VARIANT': 'lcms2',
      }).resolve(target: target);

      final rDual = await ColorocketNativeResolver(environment: <String, String>{
        'COLOROCKET_REGISTRY': serverBaseUrl(),
        'COLOROCKET_CACHE_DIR': cacheDir,
        'COLOROCKET_VARIANT': 'dual',
      }).resolve(target: target);

      expect(await rMox.file.readAsBytes(), equals(moxPayload));
      expect(await rLcms.file.readAsBytes(), equals(lcmsPayload));
      expect(await rDual.file.readAsBytes(), equals(dualPayload));
      expect(rMox.file.path, isNot(equals(rLcms.file.path)));
      expect(rLcms.file.path, isNot(equals(rDual.file.path)));
    });

    test('honors COLOROCKET_OFFLINE=1 on cold cache and COLOROCKET_LIB_PATH override',
        () async {
      final target = ColorocketTargetSpec.forTarget(OS.linux, Architecture.x64)!;
      final offlineResolver = ColorocketNativeResolver(
        environment: <String, String>{
          'COLOROCKET_REGISTRY': serverBaseUrl(),
          'COLOROCKET_CACHE_DIR': p.join(tempDir.path, 'empty_cache'),
          'COLOROCKET_OFFLINE': '1',
        },
      );
      await expectLater(
        offlineResolver.resolve(target: target),
        throwsA(isA<OfflineCacheMissException>()),
      );

      final localLib = File(p.join(tempDir.path, 'libcolorocket.so'));
      await localLib.writeAsBytes(utf8.encode('LOCAL_LIB'));
      final localResolver = ColorocketNativeResolver(
        environment: <String, String>{
          'COLOROCKET_LIB_PATH': localLib.path,
        },
      );
      final resolved = await localResolver.resolve(target: target);
      expect(resolved.file.path, equals(localLib.path));
      expect(requestCount, equals(0));
    });

    for (final name in ['libcolorocket.a', 'libcolorocket-ios-arm64.a']) {
      test('extracts iOS device $name as libcolorocket.a', () async {
        final staticBytes =
            Uint8List.fromList(utf8.encode('!<arch>\nSTATIC_IOS'));
        const asset = 'Colorocket-lcms2.xcframework.zip';
        final zipBytes = _buildZip(
          'Colorocket.xcframework/ios-arm64/$name',
          staticBytes,
        );
        routes['/v2.3.1/$asset'] = zipBytes;
        routes['/v2.3.1/SHA256SUMS'] = Uint8List.fromList(
          utf8.encode('${_sha256Hex(zipBytes)}  $asset\n'),
        );

        final target = ColorocketTargetSpec.forTarget(
          OS.iOS,
          Architecture.arm64,
          iosSdk: IOSSdk.iPhoneOS,
        )!;
        final resolver = ColorocketNativeResolver(
          environment: <String, String>{
            'COLOROCKET_REGISTRY': serverBaseUrl(),
            'COLOROCKET_CACHE_DIR': p.join(tempDir.path, 'cache_ios'),
            'COLOROCKET_VARIANT': 'lcms2',
          },
        );
        final resolved = await resolver.resolve(target: target);
        expect(resolved.isStaticArchive, isTrue);
        expect(p.basename(resolved.file.path), 'libcolorocket.a');
        expect(await resolved.file.readAsBytes(), equals(staticBytes));
      });
    }
  });
}
