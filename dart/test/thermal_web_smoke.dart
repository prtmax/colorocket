// Compile with dart compile js and load after setting globalThis.colorocketWasm
// (initialized wasm-bindgen exports) and globalThis.testCmyIcc (Uint8Array).
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:colorocket/colorocket.dart';

@JS('globalThis.testCmyIcc')
external JSUint8Array get _testCmyIcc;

void main() {
  final sdk = Colorocket.open();
  try {
    sdk.thermal.createEngine(
      dstIcc: _testCmyIcc.toDart,
      lutBytes: Uint8List.fromList('0\n255'.codeUnits),
      lutLabel: 'A\u0000B',
    );
    throw StateError('Embedded NUL in LUT label accepted');
  } on ColorocketException catch (error) {
    if (error.code != ColorocketErrorCode.config) rethrow;
  }

  ThermalOutput convert(Uint8List lut) {
    final engine = sdk.thermal.createEngine(
      dstIcc: _testCmyIcc.toDart,
      lutBytes: lut,
      lutLabel: '校准',
      options: const ThermalOptions(
        fitEnabled: false,
        lutFile: 'missing.txt',
        thermal: [
          ThermalChannelParams(enabled: false),
          ThermalChannelParams(enabled: false),
          ThermalChannelParams(enabled: false),
        ],
      ),
    );
    try {
      return engine.runSync(Uint8List(3), 1, 1);
    } finally {
      engine.dispose();
    }
  }

  final result = convert(Uint8List.fromList('12 34 56\n12 34 56\n'.codeUnits));
  if (result.planes.join(',') != '56,34,12') {
    throw StateError('Unexpected YMC output: ${result.planes}');
  }
  try {
    convert(Uint8List.fromList([0xff]));
    throw StateError('Invalid UTF-8 LUT accepted');
  } on ColorocketException catch (error) {
    if (error.code != ColorocketErrorCode.config) rethrow;
  }
}
