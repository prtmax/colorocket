import 'backend.dart';

ColorocketBackend openBackend({
  String? registry,
  String? variant,
  String? version,
  String? libraryPath,
  String? wasmUrl,
  Object? wasmModule,
}) {
  throw UnsupportedError(
    'Colorocket requires either dart:ffi (native) or dart:js_interop (web).',
  );
}
