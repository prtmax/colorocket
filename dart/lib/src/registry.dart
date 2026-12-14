/// Unified release registry and native/WASM artifact path resolution for Colorful.
class ColorfulRegistry {
  const ColorfulRegistry._();

  /// Default GitHub Releases mirror for prebuilt Colorful artifacts.
  static const String defaultRegistry =
      'https://github.com/prtmax/colorful/releases/download';

  /// Default native library version (decoupled from SDK package version).
  static const String defaultNativeVersion = '2.0.0';

  /// Default artifact version matching [defaultNativeVersion].
  static const String defaultVersion = defaultNativeVersion;

  /// Default ICC backend variant (`moxcms`).
  static const String defaultVariant = 'moxcms';

  /// Supported prebuilt library variants.
  static const Set<String> supportedVariants = <String>{
    'moxcms',
    'lcms2',
    'dual',
  };

  /// Environment variable overriding the release download registry base URL.
  static const String envRegistry = 'COLORFUL_REGISTRY';

  /// Environment variable pointing directly to a shared library file.
  static const String envLibPath = 'COLORFUL_LIB_PATH';

  /// Environment variable pointing to a directory containing `libcolorful.*`.
  static const String envLibDir = 'COLORFUL_LIB_DIR';

  /// Environment variable overriding the variant (`moxcms` / `lcms2` / `dual`).
  static const String envVariant = 'COLORFUL_VARIANT';

  /// Environment variable overriding the native library release version.
  static const String envNativeVersion = 'COLORFUL_NATIVE_VERSION';

  /// Environment variable overriding the local download cache directory.
  static const String envCacheDir = 'COLORFUL_CACHE_DIR';

  /// Environment variable disabling network downloads (`1` or `true`).
  static const String envOffline = 'COLORFUL_OFFLINE';

  /// Resolve the registry base URL (trimmed of trailing slashes).
  static String resolveRegistryUrl({
    String? registry,
    Map<String, String>? environment,
  }) {
    final env = environment ?? const <String, String>{};
    final raw = (registry?.trim().isNotEmpty == true)
        ? registry!.trim()
        : (env[envRegistry]?.trim().isNotEmpty == true)
            ? env[envRegistry]!.trim()
            : defaultRegistry;
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  /// Resolve and validate the ICC backend variant (`moxcms`, `lcms2`, or `dual`).
  static String resolveVariant({
    String? variant,
    Map<String, String>? environment,
  }) {
    final env = environment ?? const <String, String>{};
    final raw = (variant?.trim().isNotEmpty == true)
        ? variant!.trim().toLowerCase()
        : (env[envVariant]?.trim().isNotEmpty == true)
            ? env[envVariant]!.trim().toLowerCase()
            : defaultVariant;
    if (!supportedVariants.contains(raw)) {
      throw ArgumentError.value(
        raw,
        'variant',
        'Unsupported Colorful variant. Expected one of: ${supportedVariants.join(', ')}',
      );
    }
    return raw;
  }

  /// Resolve the native release version (explicit > `COLORFUL_NATIVE_VERSION` > [defaultNativeVersion]).
  static String resolveVersion({
    String? version,
    Map<String, String>? environment,
  }) {
    final env = environment ?? const <String, String>{};
    final raw = (version?.trim().isNotEmpty == true)
        ? version!.trim()
        : (env[envNativeVersion]?.trim().isNotEmpty == true)
            ? env[envNativeVersion]!.trim()
            : defaultNativeVersion;
    return normalizeVersion(raw);
  }

  /// Normalize a version string (stripping any leading `v`).
  static String normalizeVersion(String? version) {
    final raw = (version?.trim().isNotEmpty == true)
        ? version!.trim()
        : defaultNativeVersion;
    return raw.startsWith('v') ? raw.substring(1) : raw;
  }

  /// Platform shared library file name for [operatingSystem].
  static String libraryFileName({required String operatingSystem}) {
    switch (operatingSystem.toLowerCase()) {
      case 'macos':
      case 'ios':
        return 'libcolorful.dylib';
      case 'windows':
        return 'colorful.dll';
      default:
        return 'libcolorful.so';
    }
  }

  /// Compute the download URL for a release artifact under [registry].
  static String downloadUrl({
    required String assetName,
    String? registry,
    String? version,
    Map<String, String>? environment,
  }) {
    final base = resolveRegistryUrl(registry: registry, environment: environment);
    final ver = normalizeVersion(version);
    return '$base/v$ver/$assetName';
  }

  /// Compute the default release archive asset name for a given platform triple.
  static String releaseArchiveName({
    required String targetTriple,
    String? version,
    String? variant,
    Map<String, String>? environment,
  }) {
    final ver = resolveVersion(version: version, environment: environment);
    final v = resolveVariant(variant: variant, environment: environment);
    final isWindows = targetTriple.toLowerCase().contains('windows');
    final ext = isWindows ? 'zip' : 'tar.gz';
    return 'colorful-v$ver-$targetTriple-$v.$ext';
  }

  /// Compute the download URL for `colorful_wasm.wasm` (for Flutter Web / JS).
  static String wasmUrl({
    String? registry,
    String? version,
    Map<String, String>? environment,
  }) {
    return downloadUrl(
      assetName: 'colorful_wasm.wasm',
      registry: registry,
      version: version,
      environment: environment,
    );
  }

  /// Build an ordered list of candidate native library paths to try loading.
  static List<String> candidateLibraryPaths({
    required String operatingSystem,
    String? libraryPath,
    String? libraryDir,
    String? variant,
    Map<String, String>? environment,
  }) {
    final env = environment ?? const <String, String>{};
    final sep = operatingSystem.toLowerCase() == 'windows' ? r'\' : '/';
    final libName = libraryFileName(operatingSystem: operatingSystem);
    final resolvedVariant =
        resolveVariant(variant: variant, environment: environment);

    final candidates = <String>[];
    void addUnique(String? path) {
      if (path == null) return;
      final trimmed = path.trim();
      if (trimmed.isEmpty) return;
      if (!candidates.contains(trimmed)) {
        candidates.add(trimmed);
      }
    }

    // 1. Explicit argument
    addUnique(libraryPath);

    // 2. COLORFUL_LIB_PATH environment variable
    addUnique(env[envLibPath]);

    // 3. Explicit libraryDir or COLORFUL_LIB_DIR environment variable
    final dir = (libraryDir?.trim().isNotEmpty == true)
        ? libraryDir!.trim()
        : env[envLibDir]?.trim();
    if (dir != null && dir.isNotEmpty) {
      final cleanDir = dir.endsWith('/') || dir.endsWith(r'\')
          ? dir.substring(0, dir.length - 1)
          : dir;
      // Variant-specific subdirectory first, then direct file
      addUnique('$cleanDir$sep$resolvedVariant$sep$libName');
      addUnique('$cleanDir$sep$libName');
    }

    // 4. Local relative / system dynamic linker search
    addUnique(libName);

    return candidates;
  }
}

/// Resolved configuration captured when opening a [Colorful] handle.
class ColorfulConfig {
  const ColorfulConfig({
    required this.registry,
    required this.version,
    required this.variant,
    this.libraryPath,
    this.wasmUrl,
  });

  final String registry;
  final String version;
  final String variant;
  final String? libraryPath;
  final String? wasmUrl;
}
