import 'dart:io';
import 'dart:typed_data';

import 'package:colorocket/colorocket.dart';

Future<void> main(List<String> args) async {
  final sdk = Colorocket.open();
  stdout.writeln('Colorocket library version: ${sdk.version}');

  // 1. General print image processing (`ColorocketImage`)
  const width = 4;
  const height = 2;
  final rgb = Uint8List.fromList(<int>[
    255, 0, 0, 0, 255, 0, 0, 0, 255, 128, 128, 128,
    255, 255, 0, 0, 255, 255, 255, 0, 255, 32, 64, 96,
  ]);
  final mono = sdk.image.rgbToMonoDarknessSync(rgb, width, height);
  final dithered = sdk.halftone.ditherSync(
    algorithm: DitherAlgorithm.floydSteinberg,
    input: mono,
    width: width,
    height: height,
    channels: 1,
    threshold: 128,
  );
  final packed = sdk.halftone.packBitsMsbSync(
    channelIn: dithered,
    width: width,
    rows: height,
  );
  final compressed = sdk.codec.t82EncodeBandSync(
    packedBits: packed.packedBits,
    alignedWidth: packed.alignedWidth,
    rows: packed.rows,
  );
  stdout.writeln(
    'Halftoned ${width}x$height -> ${packed.packedBits.length}B packed -> ${compressed.length}B T.82',
  );

  // 2. Thermal rgb2cmy pipeline (`ColorocketThermalEngine`)
  final dstProfilePath = args.isNotEmpty ? args.first : null;
  final engine = sdk.thermal.createEngine(
    options: ThermalOptions(
      dstProfile: dstProfilePath,
      fitEnabled: false,
      sharpenEnabled: false,
      lutEnabled: false,
    ),
  );
  try {
    final result = await engine.run(rgb, width, height);
    stdout.writeln(
      'Thermal output: ${result.width}x${result.height} (${result.planes.length} bytes)',
    );
  } finally {
    engine.dispose();
  }
}
