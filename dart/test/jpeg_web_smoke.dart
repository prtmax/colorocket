import 'dart:typed_data';

import 'package:colorocket/colorocket.dart';
import 'package:crypto/crypto.dart';

Future<void> main() async {
  final codec = Colorocket.open().codec;
  final rgba = Uint8List.fromList(
      List.generate(17 * 9 * 4, (index) => (index * 37) % 256));
  for (final chroma in JpegChromaSubsampling.values) {
    final sync = codec.encodeJpegRgbaSync(
        rgba: rgba, width: 17, height: 9, quality: 90, chroma: chroma);
    final asyncBytes = await codec.encodeJpegRgba(
        rgba: rgba, width: 17, height: 9, quality: 90, chroma: chroma);
    final expected = chroma == JpegChromaSubsampling.yuv444
        ? '27e8b9a168dd711d716bbbd6d3362179dc52a4423c730ca47845648f23ea776c'
        : '1be40d7851e9763b8feeafb16b13c74bce7bb625a16cf94867a05b1371735647';
    if (sha256.convert(sync).toString() != expected ||
        sha256.convert(asyncBytes).toString() != expected) {
      throw StateError('JPEG output differs from native for $chroma');
    }
  }
  print('JPEG Web smoke test passed');
}
