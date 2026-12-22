/// First-class Dart / Flutter v2.3.0 SDK for Colorocket.
///
/// Exposes a single root handle [Colorocket] with 6 isolated namespaces:
/// - `colorocket.color` — General ICC color management
/// - `colorocket.image` — Channel splitting, alpha blending, EXIF orientation, canvas geometry
/// - `colorocket.halftone` — Dithering, streaming strip dithering, 1-bit MSB bit packing
/// - `colorocket.codec` — JPEG, ITU-T T.82 (JBIG-1) and LZO1X codecs
/// - `colorocket.sublimation` — Dye-sublimation Y/M/C/K/O/S/W ribbon plane encoders
/// - `colorocket.thermal` — Isolated proprietary thermal `rgb2cmy` pipeline
library colorocket;

export 'src/colorocket.dart';
export 'src/registry.dart';
export 'src/types.dart';
