/// First-class Dart / Flutter v2.0.0 SDK for Colorful.
///
/// Exposes a single root handle [Colorful] with 6 isolated namespaces:
/// - `colorful.color` — General ICC color management
/// - `colorful.image` — Channel splitting, alpha blending, EXIF orientation, canvas geometry
/// - `colorful.halftone` — Dithering, streaming strip dithering, 1-bit MSB bit packing
/// - `colorful.codec` — ITU-T T.82 (JBIG-1) and LZO1X codecs
/// - `colorful.sublimation` — Dye-sublimation Y/M/C/K/O/S/W ribbon plane encoders
/// - `colorful.thermal` — Isolated proprietary thermal `rgb2cmy` pipeline
library colorful;

export 'src/colorful.dart';
export 'src/registry.dart';
export 'src/types.dart';
