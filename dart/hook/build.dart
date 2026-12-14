import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:colorful/src/hook/resolver.dart';
import 'package:hooks/hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) {
      return;
    }

    final codeConfig = input.config.code;
    final target = ColorfulTargetSpec.forTarget(
      codeConfig.targetOS,
      codeConfig.targetArchitecture,
      iosSdk: codeConfig.targetOS == OS.iOS ? codeConfig.iOS.targetSdk : null,
    );
    if (target == null) {
      return;
    }

    final mergedEnv = <String, String>{...Platform.environment};
    for (final key in kColorfulHookConfigKeys) {
      final defined = input.userDefines[key];
      if (defined != null && defined.toString().trim().isNotEmpty) {
        mergedEnv[key] = defined.toString().trim();
      }
    }

    final resolver = ColorfulNativeResolver(environment: mergedEnv);
    final ResolvedNativeLibrary resolved;
    try {
      resolved = await resolver.resolve(target: target);
    } on NativeResolutionFailedException catch (e) {
      final hasExplicitOverride =
          input.userDefines['COLORFUL_REGISTRY'] != null ||
              input.userDefines['COLORFUL_LIB_PATH'] != null ||
              input.userDefines['COLORFUL_LIB_DIR'] != null ||
              mergedEnv.containsKey('COLORFUL_LIB_PATH') ||
              mergedEnv.containsKey('COLORFUL_LIB_DIR');
      // Dart's semi-hermetic hook runner strips custom COLORFUL_* environment
      // variables during local `dart test` / unreleased checkouts. When no
      // explicit user_defines override was set and the default GitHub release
      // is unreachable (e.g. private repo or pre-release), defer to runtime
      // COLORFUL_LIB_PATH / COLORFUL_LIB_DIR lookup in backend_native.dart.
      if (hasExplicitOverride) {
        rethrow;
      }
      stderr.writeln(
        'colorful hook: prebuilt download unavailable ($e); '
        'deferring native library loading to runtime COLORFUL_LIB_PATH / COLORFUL_LIB_DIR.',
      );
      return;
    }
    var library = resolved.file;

    if (resolved.isStaticArchive) {
      // Flutter embeds dynamic code assets. Link this architecture of the
      // verified static Apple library into a single-arch `.dylib`.
      final sdk = target.appleSdk ?? 'iphoneos';
      final arch = codeConfig.targetArchitecture == Architecture.arm64
          ? 'arm64'
          : 'x86_64';
      final triple = switch (sdk) {
        'macosx' => '$arch-apple-macos10.15',
        'iphoneos' => '$arch-apple-ios13.0',
        _ => '$arch-apple-ios13.0-simulator',
      };
      final dylib = File.fromUri(
        input.outputDirectory.resolve(target.libraryFileName),
      );
      await dylib.parent.create(recursive: true);
      final result = await Process.run('xcrun', <String>[
        '--sdk',
        sdk,
        'clang',
        '-target',
        triple,
        '-dynamiclib',
        '-Xlinker',
        '-force_load',
        '-Xlinker',
        library.path,
        '-install_name',
        '@rpath/${target.libraryFileName}',
        '-o',
        dylib.path,
      ]);
      if (result.exitCode != 0) {
        throw StateError(
          'Apple native asset link failed (${result.exitCode}): ${result.stderr}',
        );
      }
      library = dylib;
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: kColorfulAssetName,
        linkMode: DynamicLoadingBundled(),
        file: library.uri,
      ),
    );
  });
}
