import 'backend.dart';

ColorfulBackend openBackend({
  String? registry,
  String? variant,
  String? version,
  String? libraryPath,
  String? wasmUrl,
  Object? wasmModule,
}) {
  throw UnsupportedError(
    'Colorful requires either dart:ffi (native) or dart:js_interop (web).',
  );
}
