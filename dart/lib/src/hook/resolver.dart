import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../registry.dart';

/// Decoupled default native library release version.
const String kDefaultNativeVersion = ColorocketRegistry.defaultNativeVersion;

/// Native asset identifier emitted by `hook/build.dart`.
const String kColorocketAssetName = 'colorocket_native';

/// User-define / environment variable keys honored by `hook/build.dart`.
const List<String> kColorocketHookConfigKeys = <String>[
  ColorocketRegistry.envVariant,
  ColorocketRegistry.envRegistry,
  ColorocketRegistry.envNativeVersion,
  ColorocketRegistry.envLibPath,
  ColorocketRegistry.envLibDir,
  ColorocketRegistry.envCacheDir,
  ColorocketRegistry.envOffline,
];

/// Base exception for native binary resolution errors.
sealed class ColorocketResolverException implements Exception {
  const ColorocketResolverException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when `COLOROCKET_OFFLINE=1` is set and no verified local cache exists.
final class OfflineCacheMissException extends ColorocketResolverException {
  const OfflineCacheMissException(super.message);
}

/// Thrown when a downloaded artifact's SHA-256 does not match `SHA256SUMS`.
final class ChecksumMismatchException extends ColorocketResolverException {
  const ChecksumMismatchException(super.message);
}

/// Thrown when an archive violates path safety rules (traversal, symlinks, etc.).
final class ArchiveSafetyException extends ColorocketResolverException {
  const ArchiveSafetyException(super.message);
}

/// Thrown when local overrides or network downloads fail.
final class NativeResolutionFailedException extends ColorocketResolverException {
  const NativeResolutionFailedException(super.message);
}

/// Outcome returned by [ColorocketNativeResolver.resolve].
final class ResolvedNativeLibrary {
  const ResolvedNativeLibrary({
    required this.file,
    required this.target,
    required this.linkMode,
    this.isStaticArchive = false,
  });

  final File file;
  final ColorocketTargetSpec target;
  final LinkMode linkMode;

  /// True when [file] is a static archive (e.g., Apple iOS `.a` or static
  /// framework binary) that `hook/build.dart` must link into a dynamic library.
  final bool isStaticArchive;
}

/// Describes target naming and layout for a single native platform/arch pair.
final class ColorocketTargetSpec {
  const ColorocketTargetSpec({
    required this.targetId,
    required this.platform,
    required this.arch,
    required this.isTarGz,
    required this.libraryFileName,
    this.isXcframework = false,
    this.appleSdk,
    this.appleSlice,
  });

  final String targetId;
  final String platform;
  final String arch;
  final bool isTarGz;
  final String libraryFileName;
  final bool isXcframework;
  final String? appleSdk;
  final String? appleSlice;

  /// Returns the release archive filename for [version] and [variant].
  String archiveName({
    required String version,
    required String variant,
  }) {
    final ver = ColorocketRegistry.normalizeVersion(version);
    final v = ColorocketRegistry.resolveVariant(variant: variant);
    if (isXcframework) {
      return v == ColorocketRegistry.defaultVariant
          ? 'Colorocket.xcframework.zip'
          : 'Colorocket-$v.xcframework.zip';
    }
    final ext = isTarGz ? 'tar.gz' : 'zip';
    return 'colorocket-v$ver-$platform-$arch-$v.$ext';
  }

  /// Maps Dart Native Assets `(os, arch, iosSdk)` to a release target spec.
  static ColorocketTargetSpec? forTarget(
    OS os,
    Architecture arch, {
    IOSSdk? iosSdk,
  }) {
    if (os == OS.linux) {
      final archName = switch (arch) {
        Architecture.x64 => 'x86_64',
        Architecture.arm64 => 'aarch64',
        Architecture.arm => 'armv7',
        _ => null,
      };
      if (archName == null) return null;
      return ColorocketTargetSpec(
        targetId: 'linux-$archName',
        platform: 'linux',
        arch: archName,
        isTarGz: true,
        libraryFileName: 'libcolorocket.so',
      );
    }

    if (os == OS.windows) {
      final archName = switch (arch) {
        Architecture.x64 => 'x86_64',
        Architecture.arm64 => 'aarch64',
        Architecture.ia32 => 'x86',
        _ => null,
      };
      if (archName == null) return null;
      return ColorocketTargetSpec(
        targetId: 'windows-$archName',
        platform: 'windows',
        arch: archName,
        isTarGz: false,
        libraryFileName: 'colorocket.dll',
      );
    }

    if (os == OS.android) {
      final abi = switch (arch) {
        Architecture.arm64 => 'arm64-v8a',
        Architecture.arm => 'armeabi-v7a',
        Architecture.x64 => 'x86_64',
        Architecture.ia32 => 'x86',
        _ => null,
      };
      if (abi == null) return null;
      return ColorocketTargetSpec(
        targetId: 'android-$abi',
        platform: 'android',
        arch: abi,
        isTarGz: true,
        libraryFileName: 'libcolorocket.so',
      );
    }

    if (os == OS.macOS) {
      if (arch != Architecture.arm64 && arch != Architecture.x64) {
        return null;
      }
      return const ColorocketTargetSpec(
        targetId: 'macos-universal',
        platform: 'macos',
        arch: 'universal',
        isTarGz: true,
        libraryFileName: 'libcolorocket.dylib',
        appleSdk: 'macosx',
      );
    }

    if (os == OS.iOS) {
      final simulator = iosSdk == IOSSdk.iPhoneSimulator;
      if (arch != Architecture.arm64 && !(arch == Architecture.x64 && simulator)) {
        return null;
      }
      final slice = simulator ? 'ios-arm64_x86_64-simulator' : 'ios-arm64';
      return ColorocketTargetSpec(
        targetId: 'ios-$slice',
        platform: 'ios',
        arch: slice,
        isTarGz: false,
        libraryFileName: 'libcolorocket.dylib',
        isXcframework: true,
        appleSdk: simulator ? 'iphonesimulator' : 'iphoneos',
        appleSlice: slice,
      );
    }

    return null;
  }
}

/// Computes the lowercase hex SHA-256 digest of [file].
Future<String> sha256File(File file) async {
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString().toLowerCase();
}

/// Parses a `SHA256SUMS` file and returns the expected lowercase SHA-256 hex
/// digest for [filename], or `null` if not present.
String? parseSha256Sums(String content, String filename) {
  for (final rawLine in const LineSplitter().convert(content)) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) {
      continue;
    }
    final match = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$').firstMatch(line);
    if (match == null) continue;
    final hash = match.group(1)!.toLowerCase();
    final entryName = p.posix.basename(match.group(2)!.trim().replaceAll('\\', '/'));
    if (entryName == filename) {
      return hash;
    }
  }
  return null;
}

const Set<String> _windowsReservedNames = <String>{
  'con', 'prn', 'aux', 'nul',
  'com1', 'com2', 'com3', 'com4', 'com5', 'com6', 'com7', 'com8', 'com9',
  'lpt1', 'lpt2', 'lpt3', 'lpt4', 'lpt5', 'lpt6', 'lpt7', 'lpt8', 'lpt9',
};

/// Validates an archive member path against traversal and reserved components.
List<String> validateSafeArchivePath(String rawName) {
  if (rawName.isEmpty || rawName.contains('\\')) {
    throw ArchiveSafetyException('Unsafe archive path: $rawName');
  }
  final normalized =
      rawName.endsWith('/') ? rawName.substring(0, rawName.length - 1) : rawName;
  if (normalized.isEmpty || normalized == '.') {
    return const <String>[];
  }
  if (normalized.startsWith('/')) {
    throw ArchiveSafetyException('Absolute archive path: $rawName');
  }
  final parts = <String>[];
  for (final part in normalized.split('/')) {
    if (part.isEmpty || part == '.') {
      continue;
    }
    final dot = part.indexOf('.');
    final base = (dot == -1 ? part : part.substring(0, dot)).toLowerCase();
    final hasControl = part.codeUnits.any((u) => u < 32);
    if (part == '..' ||
        part.contains(':') ||
        part.endsWith(' ') ||
        part.endsWith('.') ||
        hasControl ||
        _windowsReservedNames.contains(base)) {
      throw ArchiveSafetyException('Unsafe archive component: $rawName');
    }
    parts.add(part);
  }
  return parts;
}

/// Checks whether [file] starts with the Unix `ar` magic (`!<arch>\n`),
/// indicating a static library archive (`.a` or static Mach-O framework).
Future<bool> isStaticArchiveFile(File file) async {
  if (file.path.endsWith('.a')) {
    return true;
  }
  final raf = await file.open();
  try {
    final header = await raf.read(8);
    // Single-arch static archive: "!<arch>\n"
    if (header.length >= 8 &&
        utf8.decode(header, allowMalformed: true) == '!<arch>\n') {
      return true;
    }
    // Universal Mach-O fat binary wrapping static archives (0xCAFEBABE / 0xBEBAFECA)
    // is handled by checking if path is inside an xcframework without .dylib extension.
    return false;
  } finally {
    await raf.close();
  }
}

/// Prebuilt-only native library resolver for `hook/build.dart`.
///
/// Contains ZERO build-from-source logic. Resolution order:
/// 1. `COLOROCKET_LIB_PATH`
/// 2. `COLOROCKET_LIB_DIR` (`{dir}/{variant}/{lib}` then `{dir}/{lib}`)
/// 3. Verified local cache (`{cacheDir}/v{version}/{variant}/{targetId}`)
/// 4. Download from `COLOROCKET_REGISTRY` + verify SHA-256 against `SHA256SUMS`
final class ColorocketNativeResolver {
  ColorocketNativeResolver({
    Map<String, String>? environment,
    HttpClient Function()? httpClientFactory,
  })  : environment = environment ?? Platform.environment,
        _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final Map<String, String> environment;
  final HttpClient Function() _httpClientFactory;

  /// Effective native version (`COLOROCKET_NATIVE_VERSION` or [kDefaultNativeVersion]).
  String get version => ColorocketRegistry.resolveVersion(environment: environment);

  /// Effective ICC variant (`COLOROCKET_VARIANT` or `moxcms`).
  String get variant => ColorocketRegistry.resolveVariant(environment: environment);

  /// Effective download registry base URL (`COLOROCKET_REGISTRY` or GitHub Releases).
  String get registry =>
      ColorocketRegistry.resolveRegistryUrl(environment: environment);

  /// Whether offline mode is enabled (`COLOROCKET_OFFLINE=1|true`).
  bool get isOffline {
    final raw = environment[ColorocketRegistry.envOffline]?.trim().toLowerCase() ?? '';
    return raw == '1' || raw == 'true';
  }

  /// Resolves the cache root honoring `COLOROCKET_CACHE_DIR`.
  Directory cacheDirectory() {
    final override = environment[ColorocketRegistry.envCacheDir]?.trim();
    if (override != null && override.isNotEmpty) {
      return Directory(override);
    }
    if (Platform.isMacOS) {
      final home = environment['HOME'] ?? '.';
      return Directory(p.join(home, 'Library', 'Caches', 'colorocket'));
    }
    if (Platform.isWindows) {
      final localAppData =
          environment['LOCALAPPDATA'] ?? environment['USERPROFILE'] ?? '.';
      return Directory(p.join(localAppData, 'colorocket', 'cache'));
    }
    final home = environment['HOME'] ?? '.';
    return Directory(p.join(home, '.cache', 'colorocket'));
  }

  /// Resolves the prebuilt native library for [target].
  Future<ResolvedNativeLibrary> resolve({
    required ColorocketTargetSpec target,
  }) async {
    // 1. Direct file override: COLOROCKET_LIB_PATH
    final libPath = environment[ColorocketRegistry.envLibPath]?.trim();
    if (libPath != null && libPath.isNotEmpty) {
      final file = File(libPath);
      if (!file.existsSync()) {
        throw NativeResolutionFailedException(
          'COLOROCKET_LIB_PATH does not exist: $libPath',
        );
      }
      final isStatic = await isStaticArchiveFile(file);
      return ResolvedNativeLibrary(
        file: file,
        target: target,
        linkMode: isStatic ? StaticLinking() : DynamicLoadingBundled(),
        isStaticArchive: isStatic,
      );
    }

    // 2. Directory override: COLOROCKET_LIB_DIR
    final libDir = environment[ColorocketRegistry.envLibDir]?.trim();
    if (libDir != null && libDir.isNotEmpty) {
      final candidates = <String>[
        p.join(libDir, variant, target.libraryFileName),
        p.join(libDir, target.libraryFileName),
        if (target.isXcframework) p.join(libDir, variant, 'libcolorocket.a'),
        if (target.isXcframework) p.join(libDir, 'libcolorocket.a'),
      ];
      for (final candidate in candidates) {
        final file = File(candidate);
        if (file.existsSync()) {
          final isStatic = await isStaticArchiveFile(file);
          return ResolvedNativeLibrary(
            file: file,
            target: target,
            linkMode: isStatic ? StaticLinking() : DynamicLoadingBundled(),
            isStaticArchive: isStatic,
          );
        }
      }
      throw NativeResolutionFailedException(
        'COLOROCKET_LIB_DIR ($libDir) is missing ${target.libraryFileName}',
      );
    }

    // 3. Verified local cache
    final cache = cacheDirectory();
    final dest = Directory(
      p.join(cache.path, 'v$version', variant, target.targetId),
    );
    final cachedFile = await _findVerifiedCache(dest, target);
    if (cachedFile != null) {
      final isStatic =
          target.isXcframework || await isStaticArchiveFile(cachedFile);
      return ResolvedNativeLibrary(
        file: cachedFile,
        target: target,
        linkMode: isStatic ? StaticLinking() : DynamicLoadingBundled(),
        isStaticArchive: isStatic,
      );
    }

    // 4. Download under file lock
    final lockFile = File(
      p.join(cache.path, 'v$version-$variant-${target.targetId}.lock'),
    );
    return _withFileLock(lockFile, () async {
      final rechecked = await _findVerifiedCache(dest, target);
      if (rechecked != null) {
        final isStatic =
            target.isXcframework || await isStaticArchiveFile(rechecked);
        return ResolvedNativeLibrary(
          file: rechecked,
          target: target,
          linkMode: isStatic ? StaticLinking() : DynamicLoadingBundled(),
          isStaticArchive: isStatic,
        );
      }

      if (isOffline) {
        throw OfflineCacheMissException(
          'COLOROCKET_OFFLINE=1 and no verified cache exists at ${dest.path}',
        );
      }

      final extracted = await _downloadVerifyAndExtract(
        cache: cache,
        dest: dest,
        target: target,
      );
      final isStatic =
          target.isXcframework || await isStaticArchiveFile(extracted);
      return ResolvedNativeLibrary(
        file: extracted,
        target: target,
        linkMode: isStatic ? StaticLinking() : DynamicLoadingBundled(),
        isStaticArchive: isStatic,
      );
    });
  }

  Future<File?> _findVerifiedCache(
    Directory dest,
    ColorocketTargetSpec target,
  ) async {
    final marker = File(p.join(dest.path, '.complete'));
    if (!marker.existsSync()) {
      return null;
    }
    try {
      final lines = const LineSplitter().convert(await marker.readAsString());
      if (lines.isEmpty) return null;
      final expectedHash = lines[0].trim().toLowerCase();
      final relPath = lines.length >= 2 && lines[1].trim().isNotEmpty
          ? lines[1].trim()
          : target.libraryFileName;
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(expectedHash)) {
        return null;
      }
      final file = File(p.joinAll(<String>[dest.path, ...relPath.split('/')]));
      if (!file.existsSync()) {
        return null;
      }
      final actual = await sha256File(file);
      return actual == expectedHash ? file : null;
    } on FileSystemException {
      return null;
    }
  }

  Future<File> _downloadVerifyAndExtract({
    required Directory cache,
    required Directory dest,
    required ColorocketTargetSpec target,
  }) async {
    final asset = target.archiveName(version: version, variant: variant);
    final archiveUrl = Uri.parse('$registry/v$version/$asset');
    final sumsUrl = Uri.parse('$registry/v$version/SHA256SUMS');

    final staging = Directory(p.join(cache.path, 'staging'));
    await staging.create(recursive: true);
    final nonce = _nonce();
    final archiveFile = File(p.join(staging.path, '$asset.tmp.$nonce'));
    final sumsFile = File(p.join(staging.path, 'SHA256SUMS.tmp.$nonce'));
    final extractDir = Directory(p.join(staging.path, 'extract.$nonce'));

    try {
      await _downloadWithRetry(sumsUrl, sumsFile);
      final sumsContent = await sumsFile.readAsString();
      final expectedSha = parseSha256Sums(sumsContent, asset);
      if (expectedSha == null) {
        throw ChecksumMismatchException(
          '$asset not found in SHA256SUMS at $sumsUrl',
        );
      }

      await _downloadWithRetry(archiveUrl, archiveFile);
      final actualSha = await sha256File(archiveFile);
      if (actualSha != expectedSha) {
        throw ChecksumMismatchException(
          'SHA-256 mismatch for $asset: expected $expectedSha, got $actualSha',
        );
      }

      await extractDir.create(recursive: true);
      final relPath = await _extractTargetLibrary(
        archiveFile: archiveFile,
        destination: extractDir,
        target: target,
      );
      final extractedFile = File(
        p.joinAll(<String>[extractDir.path, ...relPath.split('/')]),
      );
      final extractedSha = await sha256File(extractedFile);
      final marker = File(p.join(extractDir.path, '.complete'));
      await marker.writeAsString('$extractedSha\n$relPath\n', flush: true);

      await dest.parent.create(recursive: true);
      if (dest.existsSync()) {
        await dest.delete(recursive: true);
      }
      await extractDir.rename(dest.path);
      return File(p.joinAll(<String>[dest.path, ...relPath.split('/')]));
    } finally {
      if (archiveFile.existsSync()) {
        await archiveFile.delete();
      }
      if (sumsFile.existsSync()) {
        await sumsFile.delete();
      }
      if (extractDir.existsSync()) {
        await extractDir.delete(recursive: true);
      }
    }
  }

  /// Extracts the target library from [archiveFile] into [destination] and
  /// returns its POSIX relative path within [destination].
  Future<String> _extractTargetLibrary({
    required File archiveFile,
    required Directory destination,
    required ColorocketTargetSpec target,
  }) async {
    final bytes = await archiveFile.readAsBytes();
    final Archive archive;
    if (target.isTarGz) {
      final tarBytes = const GZipDecoder().decodeBytes(bytes);
      archive = TarDecoder().decodeBytes(tarBytes);
    } else {
      archive = ZipDecoder().decodeBytes(bytes);
    }

    final destRoot = p.canonicalize(destination.path);
    ArchiveFile? matchedEntry;
    List<String>? matchedParts;

    for (final entry in archive) {
      final parts = validateSafeArchivePath(entry.name);
      if (parts.isEmpty) continue;
      if (parts.first.toLowerCase() == '.complete') {
        throw const ArchiveSafetyException('Reserved .complete path in archive');
      }
      if (entry.isSymbolicLink) {
        throw ArchiveSafetyException('Symlinks are not permitted: ${entry.name}');
      }
      if (entry.isDirectory) continue;

      final relPosix = parts.join('/');
      if (_matchesTargetPayload(relPosix, parts, target)) {
        matchedEntry = entry;
        matchedParts = parts;
        break;
      }
    }

    if (matchedEntry == null || matchedParts == null) {
      throw ArchiveSafetyException(
        'Target payload for ${target.targetId} (${target.libraryFileName}) '
        'not found in ${p.basename(archiveFile.path)}',
      );
    }

    final outFileName = target.isXcframework
        ? (matchedParts.last.endsWith('.a')
            ? matchedParts.last
            : 'libcolorocket.a')
        : target.libraryFileName;
    final targetPath = p.join(destRoot, outFileName);
    if (!p.isWithin(destRoot, targetPath)) {
      throw ArchiveSafetyException('Archive path escapes root: $outFileName');
    }
    final outFile = File(targetPath);
    await outFile.parent.create(recursive: true);
    final content = matchedEntry.content;
    await outFile.writeAsBytes(content, flush: true);
    return outFileName;
  }

  bool _matchesTargetPayload(
    String relPosix,
    List<String> parts,
    ColorocketTargetSpec target,
  ) {
    final baseName = parts.last;
    if (!target.isXcframework) {
      return baseName == target.libraryFileName;
    }
    final slice = target.appleSlice;
    if (slice != null && !parts.contains(slice)) {
      return false;
    }
    // Match static library (`libcolorocket.a`) or framework binary (`Colorocket`).
    return baseName == 'libcolorocket.a' ||
        baseName == 'Colorocket' ||
        baseName == target.libraryFileName;
  }

  Future<void> _downloadWithRetry(Uri url, File output) async {
    const delays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 500),
      Duration(milliseconds: 1500),
    ];
    Object? lastError;
    for (var i = 0; i < delays.length; i++) {
      if (delays[i] > Duration.zero) {
        await Future<void>.delayed(delays[i]);
      }
      final client = _httpClientFactory();
      client.connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client.getUrl(url);
        final response = await request.close().timeout(
              const Duration(seconds: 60),
            );
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final sink = output.openWrite();
          try {
            var written = 0;
            await for (final chunk in response) {
              sink.add(chunk);
              written += chunk.length;
            }
            await sink.flush();
            if (response.contentLength >= 0 &&
                written != response.contentLength) {
              throw const HttpException('Incomplete download');
            }
            return;
          } finally {
            await sink.close();
          }
        }
        await response.drain<void>();
        final error = NativeResolutionFailedException(
          'HTTP ${response.statusCode} downloading $url',
        );
        if (response.statusCode < 500 || i == delays.length - 1) {
          throw error;
        }
        lastError = error;
      } on NativeResolutionFailedException {
        rethrow;
      } on Object catch (error) {
        lastError = error;
        if (i == delays.length - 1) {
          throw NativeResolutionFailedException(
            'Failed downloading $url: $error',
          );
        }
      } finally {
        client.close(force: true);
      }
    }
    throw NativeResolutionFailedException(
      'Failed downloading $url: $lastError',
    );
  }

  Future<T> _withFileLock<T>(
    File lockFile,
    Future<T> Function() action,
  ) async {
    await lockFile.parent.create(recursive: true);
    final raf = await lockFile.open(mode: FileMode.append);
    try {
      await raf.lock(FileLock.blockingExclusive);
      try {
        return await action();
      } finally {
        await raf.unlock();
      }
    } finally {
      await raf.close();
    }
  }

  static String _nonce() {
    final random = Random.secure();
    final suffix = random.nextInt(1 << 30).toRadixString(16);
    return '$pid.$suffix';
  }
}
