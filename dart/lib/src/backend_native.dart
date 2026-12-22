import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'backend.dart';
import 'bindings.dart';
import 'registry.dart';
import 'types.dart';

final Map<String, ColorocketBindings> _isolateBindingsCache =
    <String, ColorocketBindings>{};

ColorocketBindings _bindingsForPath(String libraryPath) {
  return _isolateBindingsCache.putIfAbsent(
    libraryPath,
    () => ColorocketBindings(DynamicLibrary.open(libraryPath)),
  );
}

void _check(ColorocketBindings bindings, int rc) {
  if (rc == 0) return;
  final errPtr = bindings.lastError();
  final msg =
      errPtr == nullptr ? 'Colorocket native error (code=$rc)' : errPtr.toDartString();
  throw ColorocketException(ColorocketErrorCode.fromValue(rc), msg);
}

String _readFixedCString(Array<Uint8> array, int maxLength) {
  final bytes = <int>[];
  for (var i = 0; i < maxLength; i++) {
    final b = array[i];
    if (b == 0) break;
    bytes.add(b);
  }
  return utf8.decode(bytes, allowMalformed: true);
}

Pointer<Uint8> _copyBytes(Arena arena, Uint8List bytes) {
  if (bytes.isEmpty) return nullptr;
  final ptr = arena<Uint8>(bytes.length);
  ptr.asTypedList(bytes.length).setAll(0, bytes);
  return ptr;
}

Uint8List _takeColorocketBuffer(
  ColorocketBindings bindings,
  Pointer<NativeColorocketBuffer> bufPtr,
) {
  try {
    final len = bufPtr.ref.len;
    final data = bufPtr.ref.data;
    if (len == 0 || data == nullptr) {
      return Uint8List(0);
    }
    return Uint8List.fromList(data.asTypedList(len));
  } finally {
    bindings.bufferFree(bufPtr);
  }
}

void _fillRibbonSpec(Pointer<NativeRibbonPlaneSpec> ptr, RibbonPlaneSpec spec) {
  ptr.ref
    ..printSide = spec.printSide
    ..width = spec.width
    ..height = spec.height
    ..ribbonType = spec.ribbonType
    ..printMode = spec.printMode
    ..halfOffset = spec.halfOffset;
}

void _applyThermalOptions(
  Arena arena,
  ColorocketBindings bindings,
  Pointer<NativeThermalOptions> optPtr,
  ThermalOptions? options,
) {
  bindings.thermalOptionsInitEx(optPtr, sizeOf<NativeThermalOptions>());
  if (options == null) return;

  final ref = optPtr.ref;
  if (options.frameWidth != null) ref.frameWidth = options.frameWidth!;
  if (options.frameHeight != null) ref.frameHeight = options.frameHeight!;
  if (options.fitEnabled != null) ref.fitEnabled = options.fitEnabled! ? 1 : 0;
  if (options.fitBasis != null) ref.fitBasis = options.fitBasis!.value;
  if (options.rotateLandscape != null) {
    ref.rotateLandscape = options.rotateLandscape! ? 1 : 0;
  }
  if (options.paperRgb != null) {
    if (options.paperRgb!.length != 3) {
      throw ArgumentError.value(
        options.paperRgb,
        'paperRgb',
        'paperRgb must have exactly 3 elements',
      );
    }
    for (var i = 0; i < 3; i++) {
      ref.paperRgb[i] = options.paperRgb![i];
    }
  }
  if (options.sharpenEnabled != null) {
    ref.sharpenEnabled = options.sharpenEnabled! ? 1 : 0;
  }
  if (options.sharpenRadius != null) {
    ref.sharpenRadius = options.sharpenRadius!;
  }
  if (options.sharpenThreshold != null) {
    ref.sharpenThreshold = options.sharpenThreshold!;
  }
  if (options.sharpenAmount != null) {
    ref.sharpenAmount = options.sharpenAmount!;
  }
  if (options.sharpenSigma != null) {
    ref.sharpenSigma = options.sharpenSigma!;
  }
  if (options.srcProfile != null) {
    ref.srcProfile = options.srcProfile!.toNativeUtf8(allocator: arena);
  }
  if (options.dstProfile != null) {
    ref.dstProfile = options.dstProfile!.toNativeUtf8(allocator: arena);
  }
  if (options.intent != null) ref.intent = options.intent!.value;
  if (options.blackPointCompensation != null) {
    ref.blackPointCompensation = options.blackPointCompensation! ? 1 : 0;
  }
  if (options.noPrecalc != null) ref.noPrecalc = options.noPrecalc! ? 1 : 0;
  if (options.blackMode != null) ref.blackMode = options.blackMode!.value;
  if (options.blackWeight != null) {
    if (options.blackWeight!.length != 3) {
      throw ArgumentError.value(
        options.blackWeight,
        'blackWeight',
        'blackWeight must have exactly 3 elements',
      );
    }
    for (var i = 0; i < 3; i++) {
      ref.blackWeight[i] = options.blackWeight![i];
    }
  }
  if (options.lutEnabled != null) ref.lutEnabled = options.lutEnabled! ? 1 : 0;
  if (options.channelOrder != null) {
    if (options.channelOrder!.length != 3) {
      throw ArgumentError.value(
        options.channelOrder,
        'channelOrder',
        'channelOrder must have exactly 3 elements',
      );
    }
    for (var i = 0; i < 3; i++) {
      ref.channelOrder[i] = options.channelOrder![i];
    }
  }
  if (options.lutFile != null) {
    ref.lutFile = options.lutFile!.toNativeUtf8(allocator: arena);
  }
  if (options.thermal != null) {
    if (options.thermal!.length != 3) {
      throw ArgumentError.value(
        options.thermal,
        'thermal',
        'thermal must have exactly 3 channel entries',
      );
    }
    for (var i = 0; i < 3; i++) {
      final t = options.thermal![i];
      if (t.enabled != null) ref.thermal[i].enabled = t.enabled! ? 1 : 0;
      if (t.mode != null) ref.thermal[i].mode = t.mode!.value;
      if (t.weight != null) ref.thermal[i].weight = t.weight!;
      if (t.keepRatio != null) ref.thermal[i].keepRatio = t.keepRatio!;
      if (t.up3 != null) ref.thermal[i].up3 = t.up3!;
      if (t.up2 != null) ref.thermal[i].up2 = t.up2!;
      if (t.up2s != null) ref.thermal[i].up2s = t.up2s!;
      if (t.up1 != null) ref.thermal[i].up1 = t.up1!;
      if (t.up1s != null) ref.thermal[i].up1s = t.up1s!;
      if (t.cur != null) ref.thermal[i].cur = t.cur!;
      if (t.dn != null) ref.thermal[i].dn = t.dn!;
    }
  }
}

// ---------------------------------------------------------------------------
// Top-level stateless execution helpers (shared by sync and Isolate.run)
// ---------------------------------------------------------------------------

Uint8List _execIccTransformRgba(
  String libPath,
  Uint8List? srcIcc,
  Uint8List dstIcc,
  Uint8List rgbaIn,
  int width,
  int height,
  int intent,
  bool bpc,
  int backend,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * height * 4;
    final srcPtr = srcIcc != null && srcIcc.isNotEmpty
        ? _copyBytes(arena, srcIcc)
        : nullptr;
    final dstPtr = _copyBytes(arena, dstIcc);
    final inPtr = _copyBytes(arena, rgbaIn);
    final outPtr = arena<Uint8>(outSize);

    final rc = bindings.iccTransformRgba(
      srcPtr,
      srcIcc?.length ?? 0,
      dstPtr,
      dstIcc.length,
      inPtr,
      width,
      height,
      intent,
      bpc ? 1 : 0,
      backend,
      outPtr,
      outSize,
    );
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

PreviewResult _execCmyToSrgbPreview(
  String libPath,
  Uint8List? dstIcc,
  Uint8List c,
  Uint8List m,
  Uint8List y,
  int width,
  int height,
  int backend,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final rgbSize = width * height * 3;
    final iccPtr = dstIcc != null && dstIcc.isNotEmpty
        ? _copyBytes(arena, dstIcc)
        : nullptr;
    final cPtr = _copyBytes(arena, c);
    final mPtr = _copyBytes(arena, m);
    final yPtr = _copyBytes(arena, y);
    final outPtr = arena<Uint8>(rgbSize);
    final methodBuf = arena<Uint8>(64);

    final rc = bindings.iccCmyToSrgbPreview(
      iccPtr,
      dstIcc?.length ?? 0,
      cPtr,
      mPtr,
      yPtr,
      width,
      height,
      backend,
      outPtr,
      rgbSize,
      methodBuf.cast<Utf8>(),
      64,
    );
    _check(bindings, rc);
    return PreviewResult(
      rgb: Uint8List.fromList(outPtr.asTypedList(rgbSize)),
      width: width,
      height: height,
      method: methodBuf.cast<Utf8>().toDartString(),
    );
  });
}

ProfileInfo _execProbeProfile(
  String libPath,
  Uint8List iccData,
  int backend,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final iccPtr = _copyBytes(arena, iccData);
    final infoPtr = arena<NativeProfileInfo>();
    final rc = bindings.iccProbe(iccPtr, iccData.length, backend, infoPtr);
    _check(bindings, rc);
    return ProfileInfo(
      colorspace: _readFixedCString(infoPtr.ref.colorspace, 16),
      deviceClass: _readFixedCString(infoPtr.ref.deviceClass, 16),
      pcs: _readFixedCString(infoPtr.ref.pcs, 16),
      description: _readFixedCString(infoPtr.ref.description, 256),
      channels: infoPtr.ref.channels,
    );
  });
}

Uint8List _execRgbaToRgbWhite(String libPath, Uint8List rgbaIn, int pixelCount) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = pixelCount * 3;
    final inPtr = _copyBytes(arena, rgbaIn);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.imgRgbaToRgbWhite(inPtr, pixelCount, outPtr, outSize);
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

CmykPlanes _execRgbToCmykPlanes(
  String libPath,
  Uint8List rgbIn,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final planeSize = width * height;
    final inPtr = _copyBytes(arena, rgbIn);
    final cPtr = arena<Uint8>(planeSize);
    final mPtr = arena<Uint8>(planeSize);
    final yPtr = arena<Uint8>(planeSize);
    final kPtr = arena<Uint8>(planeSize);
    final rc = bindings.imgRgbToCmykPlanes(
      inPtr,
      width,
      height,
      cPtr,
      mPtr,
      yPtr,
      kPtr,
      planeSize,
    );
    _check(bindings, rc);
    return CmykPlanes(
      c: Uint8List.fromList(cPtr.asTypedList(planeSize)),
      m: Uint8List.fromList(mPtr.asTypedList(planeSize)),
      y: Uint8List.fromList(yPtr.asTypedList(planeSize)),
      k: Uint8List.fromList(kPtr.asTypedList(planeSize)),
      width: width,
      height: height,
    );
  });
}

CmyPlanes _execRgbToCmyPlanes(
  String libPath,
  Uint8List rgbIn,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final planeSize = width * height;
    final inPtr = _copyBytes(arena, rgbIn);
    final cPtr = arena<Uint8>(planeSize);
    final mPtr = arena<Uint8>(planeSize);
    final yPtr = arena<Uint8>(planeSize);
    final rc = bindings.imgRgbToCmyPlanes(
      inPtr,
      width,
      height,
      cPtr,
      mPtr,
      yPtr,
      planeSize,
    );
    _check(bindings, rc);
    return CmyPlanes(
      c: Uint8List.fromList(cPtr.asTypedList(planeSize)),
      m: Uint8List.fromList(mPtr.asTypedList(planeSize)),
      y: Uint8List.fromList(yPtr.asTypedList(planeSize)),
      width: width,
      height: height,
    );
  });
}

Uint8List _execRgbToMonoDarkness(
  String libPath,
  Uint8List rgbIn,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * height;
    final inPtr = _copyBytes(arena, rgbIn);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.imgRgbToMonoDarkness(
      inPtr,
      width,
      height,
      outPtr,
      outSize,
    );
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

Uint8List _execVerticalLineBeautify(
  String libPath,
  Uint8List rgbaIn,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * height * 4;
    final inPtr = _copyBytes(arena, rgbaIn);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.imgVerticalLineBeautify(
      inPtr,
      width,
      height,
      outPtr,
      outSize,
    );
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

void _validateSharpenRgba(Uint8List rgbaIn, int width, int height) {
  if (width <= 0 || height <= 0 || rgbaIn.length != width * height * 4) {
    throw const ColorocketException(ColorocketErrorCode.config,
        'RGBA input must have exactly width * height * 4 bytes and non-zero dimensions');
  }
}

Uint8List _execSharpenUsmRgba(String libPath, Uint8List rgbaIn, int width,
    int height, double amount, double sigma, int radius, int threshold) {
  _validateSharpenRgba(rgbaIn, width, height);
  if (!amount.isFinite || amount < 0 || !sigma.isFinite || sigma <= 0) {
    throw const ColorocketException(ColorocketErrorCode.config,
        'USM amount must be finite and non-negative, and sigma must be finite and positive');
  }
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final size = width * height * 4;
    final outPtr = arena<Uint8>(size);
    final rc = bindings.imgSharpenUsmRgba(_copyBytes(arena, rgbaIn), width,
        height, amount, sigma, radius, threshold, outPtr, size);
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(size));
  });
}

Uint8List _execSharpenLaplacian4Rgba(String libPath, Uint8List rgbaIn,
    int width, int height, int centerQ15, int neighborQ15) {
  _validateSharpenRgba(rgbaIn, width, height);
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final size = width * height * 4;
    final outPtr = arena<Uint8>(size);
    final rc = bindings.imgSharpenLaplacian4Rgba(_copyBytes(arena, rgbaIn),
        width, height, centerQ15, neighborQ15, outPtr, size);
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(size));
  });
}

CanvasGeometry _execComputeCanvasGeometry(
  String libPath,
  CanvasGeometryRequest request,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final reqPtr = arena<NativeCanvasGeometryRequest>();
    reqPtr.ref
      ..paperWidthMm = request.paperWidthMm
      ..paperHeightMm = request.paperHeightMm
      ..dpiX = request.dpiX
      ..dpiY = request.dpiY
      ..borderless = request.borderless ? 1 : 0
      ..nup = request.nup
      ..srcWidth = request.srcWidth
      ..srcHeight = request.srcHeight
      ..roundPageDims = request.roundPageDims ? 1 : 0;

    final outPtr = arena<NativeCanvasGeometry>();
    final rc = bindings.imgCanvasGeometry(reqPtr, outPtr);
    _check(bindings, rc);

    final ref = outPtr.ref;
    final slotCount = ref.slotCount.clamp(0, colorocketMaxNupSlots);
    final slots = List<CanvasRect>.generate(slotCount, (i) {
      final s = ref.slotRects[i];
      return CanvasRect(x: s.x, y: s.y, width: s.width, height: s.height);
    }, growable: false);

    return CanvasGeometry(
      pageWidthPx: ref.pageWidthPx,
      pageHeightPx: ref.pageHeightPx,
      alignedWidthPx: ref.alignedWidthPx,
      canvasWidthPx: ref.canvasWidthPx,
      canvasHeightPx: ref.canvasHeightPx,
      nupCols: ref.nupCols,
      nupRows: ref.nupRows,
      nupSlots: ref.nupSlots,
      printableRect: CanvasRect(
        x: ref.printableRect.x,
        y: ref.printableRect.y,
        width: ref.printableRect.width,
        height: ref.printableRect.height,
      ),
      slotRects: slots,
      rotateSource: ref.rotateSource != 0,
    );
  });
}

int _execExifOrientation(String libPath, Uint8List encodedBytes) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final dataPtr = _copyBytes(arena, encodedBytes);
    final outOrientation = arena<Int32>();
    final rc = bindings.imgExifOrientation(
      dataPtr.cast<Void>(),
      encodedBytes.length,
      outOrientation,
    );
    _check(bindings, rc);
    return outOrientation.value;
  });
}

OrientedImage _execApplyOrientation(
  String libPath,
  Uint8List rgb,
  int width,
  int height,
  int orientation,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * height * 3;
    final inPtr = _copyBytes(arena, rgb);
    final outPtr = arena<Uint8>(outSize);
    final outW = arena<Int32>();
    final outH = arena<Int32>();
    final rc = bindings.imgApplyOrientation(
      inPtr,
      width,
      height,
      orientation,
      outPtr,
      outSize,
      outW,
      outH,
    );
    _check(bindings, rc);
    return OrientedImage(
      rgb: Uint8List.fromList(outPtr.asTypedList(outSize)),
      width: outW.value,
      height: outH.value,
    );
  });
}

Uint8List _execDither(
  String libPath,
  int algorithm,
  Uint8List input,
  int width,
  int height,
  int channels,
  int threshold,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * height * channels;
    final inPtr = _copyBytes(arena, input);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.halftoneDither(
      algorithm,
      inPtr,
      width,
      height,
      channels,
      threshold,
      outPtr,
      outSize,
    );
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

DitherStripResult _execDitherStrip(
  String libPath,
  int algorithm,
  Uint8List input,
  int width,
  int rows,
  bool hasNextRow,
  int channels,
  int threshold,
  int rowOffset,
  Int32List? carryErrRow,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final totalRows = rows + (hasNextRow ? 1 : 0);
    final outSize = totalRows * width * channels;
    final inPtr = _copyBytes(arena, input);
    final outPtr = arena<Uint8>(outSize);

    Pointer<Int32> carryPtr = nullptr;
    final carryLen = carryErrRow?.length ?? 0;
    if (carryErrRow != null && carryLen > 0) {
      carryPtr = arena<Int32>(carryLen);
      carryPtr.asTypedList(carryLen).setAll(0, carryErrRow);
    }

    final rc = bindings.halftoneDitherStrip(
      algorithm,
      inPtr,
      width,
      rows,
      hasNextRow ? 1 : 0,
      channels,
      threshold,
      rowOffset,
      carryPtr,
      carryLen,
      outPtr,
      outSize,
    );
    _check(bindings, rc);

    Int32List? nextCarry;
    if (carryPtr != nullptr) {
      nextCarry = Int32List.fromList(carryPtr.asTypedList(carryLen));
      if (carryErrRow != null) {
        carryErrRow.setAll(0, nextCarry);
      }
    }
    return DitherStripResult(
      data: Uint8List.fromList(outPtr.asTypedList(outSize)),
      carryErrRow: nextCarry,
    );
  });
}

PackedBitPlane _execPackBitsMsb(
  String libPath,
  Uint8List channelIn,
  int width,
  int rows,
  int threshold,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, channelIn);
    final planePtr = arena<NativePackedBitPlane>();
    final rc = bindings.halftonePackBitsMsb(
      inPtr,
      width,
      rows,
      threshold,
      planePtr,
    );
    _check(bindings, rc);

    final alignedWidth = planePtr.ref.alignedWidth;
    final stride = planePtr.ref.stride;
    final outRows = planePtr.ref.rows;
    final dotCount = planePtr.ref.dotCount;
    final bytes = _takeColorocketBuffer(bindings, planePtr.cast<NativeColorocketBuffer>());
    return PackedBitPlane(
      packedBits: bytes,
      alignedWidth: alignedWidth,
      stride: stride,
      rows: outRows,
      dotCount: dotCount,
    );
  });
}

Uint8List _execUnpackBitsMsb(
  String libPath,
  PackedBitPlane plane,
  int width,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = width * plane.rows;
    final bitsPtr = _copyBytes(arena, plane.packedBits);
    final planePtr = arena<NativePackedBitPlane>();
    planePtr.ref
      ..packedBits.data = bitsPtr
      ..packedBits.len = plane.packedBits.length
      ..alignedWidth = plane.alignedWidth
      ..stride = plane.stride
      ..rows = plane.rows
      ..dotCount = plane.dotCount;

    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.halftoneUnpackBitsMsb(planePtr, width, outPtr, outSize);
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

Uint8List _execEncodeJpegRgba(String libPath, Uint8List rgba, int width,
    int height, int quality, JpegChromaSubsampling chroma, bool optimizeHuffman) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.codecJpegEncodeRgba(
      _copyBytes(arena, rgba),
      rgba.length,
      width,
      height,
      quality,
      chroma.value,
      optimizeHuffman ? 1 : 0,
      outBuf,
    );
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execT82EncodeBand(
  String libPath,
  Uint8List packedBits,
  int alignedWidth,
  int rows,
  int options,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, packedBits);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.codecT82EncodeBand(
      inPtr,
      packedBits.length,
      alignedWidth,
      rows,
      options,
      outBuf,
    );
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execT82DecodeBand(
  String libPath,
  Uint8List jbigPayload,
  int alignedWidth,
  int rows,
  int options,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final outSize = ((alignedWidth + 7) ~/ 8) * rows;
    final inPtr = _copyBytes(arena, jbigPayload);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.codecT82DecodeBand(
      inPtr,
      jbigPayload.length,
      alignedWidth,
      rows,
      options,
      outPtr,
      outSize,
    );
    _check(bindings, rc);
    return Uint8List.fromList(outPtr.asTypedList(outSize));
  });
}

Uint8List _execLzo1xCompress(String libPath, Uint8List input) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, input);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.codecLzo1xCompress(inPtr, input.length, outBuf);
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execLzo1xDecompress(
  String libPath,
  Uint8List input,
  int expectedLength,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, input);
    final outPtr = expectedLength > 0 ? arena<Uint8>(expectedLength) : nullptr;
    final rc = bindings.codecLzo1xDecompress(
      inPtr,
      input.length,
      expectedLength,
      outPtr,
      expectedLength,
    );
    _check(bindings, rc);
    if (expectedLength == 0) return Uint8List(0);
    return Uint8List.fromList(outPtr.asTypedList(expectedLength));
  });
}

YmcPlanes _execEncodeYmc(
  String libPath,
  Uint8List rgba,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final planeSize = width * height;
    final inPtr = _copyBytes(arena, rgba);
    final yPtr = arena<Uint8>(planeSize);
    final mPtr = arena<Uint8>(planeSize);
    final cPtr = arena<Uint8>(planeSize);
    final rc = bindings.sublimEncodeYmc(
      inPtr,
      width,
      height,
      yPtr,
      mPtr,
      cPtr,
      planeSize,
    );
    _check(bindings, rc);
    return YmcPlanes(
      y: Uint8List.fromList(yPtr.asTypedList(planeSize)),
      m: Uint8List.fromList(mPtr.asTypedList(planeSize)),
      c: Uint8List.fromList(cPtr.asTypedList(planeSize)),
      width: width,
      height: height,
    );
  });
}

Uint8List _execEncodeKPlane(
  String libPath,
  Uint8List gray,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, gray);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.sublimEncodeKPlane(inPtr, width, height, outBuf);
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execEncodeOPlane(String libPath, RibbonPlaneSpec spec) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final specPtr = arena<NativeRibbonPlaneSpec>();
    _fillRibbonSpec(specPtr, spec);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.sublimEncodeOPlane(specPtr, outBuf);
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execEncodeSPlane(
  String libPath,
  Uint8List gray,
  RibbonPlaneSpec spec,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, gray);
    final specPtr = arena<NativeRibbonPlaneSpec>();
    _fillRibbonSpec(specPtr, spec);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.sublimEncodeSPlane(inPtr, gray.length, specPtr, outBuf);
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

Uint8List _execEncodeWPlane(
  String libPath,
  Uint8List gray,
  RibbonPlaneSpec spec,
) {
  final bindings = _bindingsForPath(libPath);
  return using((arena) {
    final inPtr = _copyBytes(arena, gray);
    final specPtr = arena<NativeRibbonPlaneSpec>();
    _fillRibbonSpec(specPtr, spec);
    final outBuf = arena<NativeColorocketBuffer>();
    final rc = bindings.sublimEncodeWPlane(inPtr, gray.length, specPtr, outBuf);
    _check(bindings, rc);
    return _takeColorocketBuffer(bindings, outBuf);
  });
}

ThermalOutput _execThermalRun(
  String libPath,
  int engineAddress,
  Uint8List rgb,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  final enginePtr = Pointer<NativeThermalEngine>.fromAddress(engineAddress);
  return using((arena) {
    final outWPtr = arena<Int32>();
    final outHPtr = arena<Int32>();
    final sizeRc =
        bindings.thermalOutSize(enginePtr, width, height, outWPtr, outHPtr);
    _check(bindings, sizeRc);

    final outSize = outWPtr.value * outHPtr.value * 3;
    final inPtr = _copyBytes(arena, rgb);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.thermalRun(
      enginePtr,
      inPtr,
      width,
      height,
      outPtr,
      outSize,
      outWPtr,
      outHPtr,
    );
    _check(bindings, rc);
    final notesPtr = bindings.thermalNotes(enginePtr);
    final notes = notesPtr == nullptr ? '' : notesPtr.toDartString();
    return ThermalOutput(
      planes: Uint8List.fromList(outPtr.asTypedList(outSize)),
      width: outWPtr.value,
      height: outHPtr.value,
      notes: notes,
    );
  });
}

ThermalOutput _execThermalRunEx(
  String libPath,
  int engineAddress,
  Uint8List pixels,
  int width,
  int height,
  int stride,
  int format,
) {
  final bindings = _bindingsForPath(libPath);
  final enginePtr = Pointer<NativeThermalEngine>.fromAddress(engineAddress);
  return using((arena) {
    final outWPtr = arena<Int32>();
    final outHPtr = arena<Int32>();
    final sizeRc =
        bindings.thermalOutSize(enginePtr, width, height, outWPtr, outHPtr);
    _check(bindings, sizeRc);

    final outSize = outWPtr.value * outHPtr.value * 3;
    final inPtr = _copyBytes(arena, pixels);
    final outPtr = arena<Uint8>(outSize);
    final rc = bindings.thermalRunEx(
      enginePtr,
      inPtr,
      width,
      height,
      stride,
      format,
      outPtr,
      outSize,
      outWPtr,
      outHPtr,
    );
    _check(bindings, rc);
    final notesPtr = bindings.thermalNotes(enginePtr);
    final notes = notesPtr == nullptr ? '' : notesPtr.toDartString();
    return ThermalOutput(
      planes: Uint8List.fromList(outPtr.asTypedList(outSize)),
      width: outWPtr.value,
      height: outHPtr.value,
      notes: notes,
    );
  });
}

PreviewResult _execThermalPreview(
  String libPath,
  int engineAddress,
  Uint8List planes,
  int width,
  int height,
) {
  final bindings = _bindingsForPath(libPath);
  final enginePtr = Pointer<NativeThermalEngine>.fromAddress(engineAddress);
  return using((arena) {
    final rgbSize = width * height * 3;
    final inPtr = _copyBytes(arena, planes);
    final outPtr = arena<Uint8>(rgbSize);
    final methodBuf = arena<Uint8>(64);
    final rc = bindings.thermalPreview(
      enginePtr,
      inPtr,
      width,
      height,
      outPtr,
      rgbSize,
      methodBuf.cast<Utf8>(),
      64,
    );
    _check(bindings, rc);
    return PreviewResult(
      rgb: Uint8List.fromList(outPtr.asTypedList(rgbSize)),
      width: width,
      height: height,
      method: methodBuf.cast<Utf8>().toDartString(),
    );
  });
}

// ---------------------------------------------------------------------------
// Native FFI Backend implementation
// ---------------------------------------------------------------------------

class NativeColorocketBackend implements ColorocketBackend {
  NativeColorocketBackend({
    required this.config,
    required this.libraryPath,
    required this.bindings,
  });

  @override
  final ColorocketConfig config;
  final String libraryPath;
  final ColorocketBindings bindings;

  @override
  String version() => bindings.version().toDartString();

  @override
  String moduleDir() {
    return using((arena) {
      const cap = 4096;
      final buf = arena<Uint8>(cap);
      final rc = bindings.moduleDir(buf.cast<Utf8>(), cap);
      _check(bindings, rc);
      return buf.cast<Utf8>().toDartString();
    });
  }

  // ---- color ----
  @override
  Uint8List iccTransformRgbaSync({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _execIccTransformRgba(
        libraryPath,
        srcIcc,
        dstIcc,
        rgbaIn,
        width,
        height,
        intent.value,
        bpc,
        backend.value,
      );

  @override
  Future<Uint8List> iccTransformRgba({
    Uint8List? srcIcc,
    required Uint8List dstIcc,
    required Uint8List rgbaIn,
    required int width,
    required int height,
    IccIntent intent = IccIntent.perceptual,
    bool bpc = true,
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    final path = libraryPath;
    final intentVal = intent.value;
    final backendVal = backend.value;
    return Isolate.run(
      () => _execIccTransformRgba(
        path,
        srcIcc,
        dstIcc,
        rgbaIn,
        width,
        height,
        intentVal,
        bpc,
        backendVal,
      ),
    );
  }

  @override
  PreviewResult cmyToSrgbPreviewSync({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _execCmyToSrgbPreview(
        libraryPath,
        dstIcc,
        c,
        m,
        y,
        width,
        height,
        backend.value,
      );

  @override
  Future<PreviewResult> cmyToSrgbPreview({
    Uint8List? dstIcc,
    required Uint8List c,
    required Uint8List m,
    required Uint8List y,
    required int width,
    required int height,
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    final path = libraryPath;
    final backendVal = backend.value;
    return Isolate.run(
      () => _execCmyToSrgbPreview(
        path,
        dstIcc,
        c,
        m,
        y,
        width,
        height,
        backendVal,
      ),
    );
  }

  @override
  ProfileInfo probeProfileSync(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) =>
      _execProbeProfile(libraryPath, iccData, backend.value);

  @override
  Future<ProfileInfo> probeProfile(
    Uint8List iccData, {
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    final path = libraryPath;
    final backendVal = backend.value;
    return Isolate.run(() => _execProbeProfile(path, iccData, backendVal));
  }

  // ---- image ----
  @override
  Uint8List rgbaToRgbWhiteSync(Uint8List rgbaIn, int pixelCount) =>
      _execRgbaToRgbWhite(libraryPath, rgbaIn, pixelCount);

  @override
  Future<Uint8List> rgbaToRgbWhite(Uint8List rgbaIn, int pixelCount) {
    final path = libraryPath;
    return Isolate.run(() => _execRgbaToRgbWhite(path, rgbaIn, pixelCount));
  }

  @override
  CmykPlanes rgbToCmykPlanesSync(Uint8List rgbIn, int width, int height) =>
      _execRgbToCmykPlanes(libraryPath, rgbIn, width, height);

  @override
  Future<CmykPlanes> rgbToCmykPlanes(Uint8List rgbIn, int width, int height) {
    final path = libraryPath;
    return Isolate.run(() => _execRgbToCmykPlanes(path, rgbIn, width, height));
  }

  @override
  CmyPlanes rgbToCmyPlanesSync(Uint8List rgbIn, int width, int height) =>
      _execRgbToCmyPlanes(libraryPath, rgbIn, width, height);

  @override
  Future<CmyPlanes> rgbToCmyPlanes(Uint8List rgbIn, int width, int height) {
    final path = libraryPath;
    return Isolate.run(() => _execRgbToCmyPlanes(path, rgbIn, width, height));
  }

  @override
  Uint8List rgbToMonoDarknessSync(Uint8List rgbIn, int width, int height) =>
      _execRgbToMonoDarkness(libraryPath, rgbIn, width, height);

  @override
  Future<Uint8List> rgbToMonoDarkness(Uint8List rgbIn, int width, int height) {
    final path = libraryPath;
    return Isolate.run(
      () => _execRgbToMonoDarkness(path, rgbIn, width, height),
    );
  }

  @override
  Uint8List verticalLineBeautifySync(Uint8List rgbaIn, int width, int height) =>
      _execVerticalLineBeautify(libraryPath, rgbaIn, width, height);

  @override
  Future<Uint8List> verticalLineBeautify(
    Uint8List rgbaIn,
    int width,
    int height,
  ) {
    final path = libraryPath;
    return Isolate.run(
      () => _execVerticalLineBeautify(path, rgbaIn, width, height),
    );
  }

  @override
  Uint8List sharpenUsmRgbaSync(Uint8List rgbaIn, int width, int height,
          {double amount = 1.2,
          double sigma = 1.2,
          int radius = 0,
          int threshold = 2}) =>
      _execSharpenUsmRgba(libraryPath, rgbaIn, width, height, amount, sigma,
          radius, threshold);

  @override
  Future<Uint8List> sharpenUsmRgba(Uint8List rgbaIn, int width, int height,
      {double amount = 1.2,
      double sigma = 1.2,
      int radius = 0,
      int threshold = 2}) {
    final path = libraryPath;
    return Isolate.run(() => _execSharpenUsmRgba(
        path, rgbaIn, width, height, amount, sigma, radius, threshold));
  }

  @override
  Uint8List sharpenLaplacian4RgbaSync(Uint8List rgbaIn, int width, int height,
          {int centerQ15 = 72094, int neighborQ15 = -9831}) =>
      _execSharpenLaplacian4Rgba(
          libraryPath, rgbaIn, width, height, centerQ15, neighborQ15);

  @override
  Future<Uint8List> sharpenLaplacian4Rgba(Uint8List rgbaIn, int width, int height,
      {int centerQ15 = 72094, int neighborQ15 = -9831}) {
    final path = libraryPath;
    return Isolate.run(() => _execSharpenLaplacian4Rgba(
        path, rgbaIn, width, height, centerQ15, neighborQ15));
  }

  @override
  CanvasGeometry computeCanvasGeometrySync(CanvasGeometryRequest request) =>
      _execComputeCanvasGeometry(libraryPath, request);

  @override
  Future<CanvasGeometry> computeCanvasGeometry(CanvasGeometryRequest request) {
    final path = libraryPath;
    return Isolate.run(() => _execComputeCanvasGeometry(path, request));
  }

  @override
  int exifOrientationSync(Uint8List encodedBytes) =>
      _execExifOrientation(libraryPath, encodedBytes);

  @override
  Future<int> exifOrientation(Uint8List encodedBytes) {
    final path = libraryPath;
    return Isolate.run(() => _execExifOrientation(path, encodedBytes));
  }

  @override
  OrientedImage applyOrientationSync(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) =>
      _execApplyOrientation(libraryPath, rgb, width, height, orientation);

  @override
  Future<OrientedImage> applyOrientation(
    Uint8List rgb,
    int width,
    int height,
    int orientation,
  ) {
    final path = libraryPath;
    return Isolate.run(
      () => _execApplyOrientation(path, rgb, width, height, orientation),
    );
  }

  // ---- halftone ----
  @override
  Uint8List ditherSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) =>
      _execDither(
        libraryPath,
        algorithm.value,
        input,
        width,
        height,
        channels,
        threshold,
      );

  @override
  Future<Uint8List> dither({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int height,
    required int channels,
    int threshold = 128,
  }) {
    final path = libraryPath;
    final algoVal = algorithm.value;
    return Isolate.run(
      () => _execDither(
        path,
        algoVal,
        input,
        width,
        height,
        channels,
        threshold,
      ),
    );
  }

  @override
  DitherStripResult ditherStripSync({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int rows,
    bool hasNextRow = false,
    required int channels,
    int threshold = 128,
    int rowOffset = 0,
    Int32List? carryErrRow,
  }) =>
      _execDitherStrip(
        libraryPath,
        algorithm.value,
        input,
        width,
        rows,
        hasNextRow,
        channels,
        threshold,
        rowOffset,
        carryErrRow,
      );

  @override
  Future<DitherStripResult> ditherStrip({
    required DitherAlgorithm algorithm,
    required Uint8List input,
    required int width,
    required int rows,
    bool hasNextRow = false,
    required int channels,
    int threshold = 128,
    int rowOffset = 0,
    Int32List? carryErrRow,
  }) async {
    final path = libraryPath;
    final algoVal = algorithm.value;
    final carryCopy =
        carryErrRow != null ? Int32List.fromList(carryErrRow) : null;
    final result = await Isolate.run(
      () => _execDitherStrip(
        path,
        algoVal,
        input,
        width,
        rows,
        hasNextRow,
        channels,
        threshold,
        rowOffset,
        carryCopy,
      ),
    );
    if (carryErrRow != null && result.carryErrRow != null) {
      carryErrRow.setAll(0, result.carryErrRow!);
    }
    return result;
  }

  @override
  PackedBitPlane packBitsMsbSync({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) =>
      _execPackBitsMsb(libraryPath, channelIn, width, rows, threshold);

  @override
  Future<PackedBitPlane> packBitsMsb({
    required Uint8List channelIn,
    required int width,
    required int rows,
    int threshold = 128,
  }) {
    final path = libraryPath;
    return Isolate.run(
      () => _execPackBitsMsb(path, channelIn, width, rows, threshold),
    );
  }

  @override
  Uint8List unpackBitsMsbSync(PackedBitPlane plane, int width) =>
      _execUnpackBitsMsb(libraryPath, plane, width);

  @override
  Future<Uint8List> unpackBitsMsb(PackedBitPlane plane, int width) {
    final path = libraryPath;
    return Isolate.run(() => _execUnpackBitsMsb(path, plane, width));
  }

  // ---- codec ----
  @override
  Uint8List encodeJpegRgbaSync(Uint8List rgba, int width, int height,
          int quality, JpegChromaSubsampling chroma, bool optimizeHuffman) =>
      _execEncodeJpegRgba(
          libraryPath, rgba, width, height, quality, chroma, optimizeHuffman);

  @override
  Future<Uint8List> encodeJpegRgba(Uint8List rgba, int width, int height,
      int quality, JpegChromaSubsampling chroma, bool optimizeHuffman) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeJpegRgba(
        path, rgba, width, height, quality, chroma, optimizeHuffman));
  }

  @override
  Uint8List t82EncodeBandSync({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _execT82EncodeBand(libraryPath, packedBits, alignedWidth, rows, options);

  @override
  Future<Uint8List> t82EncodeBand({
    required Uint8List packedBits,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) {
    final path = libraryPath;
    return Isolate.run(
      () => _execT82EncodeBand(path, packedBits, alignedWidth, rows, options),
    );
  }

  @override
  Uint8List t82DecodeBandSync({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) =>
      _execT82DecodeBand(libraryPath, jbigPayload, alignedWidth, rows, options);

  @override
  Future<Uint8List> t82DecodeBand({
    required Uint8List jbigPayload,
    required int alignedWidth,
    required int rows,
    int options = T82Options.defaultOptions,
  }) {
    final path = libraryPath;
    return Isolate.run(
      () => _execT82DecodeBand(path, jbigPayload, alignedWidth, rows, options),
    );
  }

  @override
  Uint8List lzo1xCompressSync(Uint8List input) =>
      _execLzo1xCompress(libraryPath, input);

  @override
  Future<Uint8List> lzo1xCompress(Uint8List input) {
    final path = libraryPath;
    return Isolate.run(() => _execLzo1xCompress(path, input));
  }

  @override
  Uint8List lzo1xDecompressSync(Uint8List input, int expectedLength) =>
      _execLzo1xDecompress(libraryPath, input, expectedLength);

  @override
  Future<Uint8List> lzo1xDecompress(Uint8List input, int expectedLength) {
    final path = libraryPath;
    return Isolate.run(() => _execLzo1xDecompress(path, input, expectedLength));
  }

  // ---- sublimation ----
  @override
  YmcPlanes encodeYmcSync(Uint8List rgba, int width, int height) =>
      _execEncodeYmc(libraryPath, rgba, width, height);

  @override
  Future<YmcPlanes> encodeYmc(Uint8List rgba, int width, int height) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeYmc(path, rgba, width, height));
  }

  @override
  Uint8List encodeKPlaneSync(Uint8List gray, int width, int height) =>
      _execEncodeKPlane(libraryPath, gray, width, height);

  @override
  Future<Uint8List> encodeKPlane(Uint8List gray, int width, int height) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeKPlane(path, gray, width, height));
  }

  @override
  Uint8List encodeOPlaneSync(RibbonPlaneSpec spec) =>
      _execEncodeOPlane(libraryPath, spec);

  @override
  Future<Uint8List> encodeOPlane(RibbonPlaneSpec spec) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeOPlane(path, spec));
  }

  @override
  Uint8List encodeSPlaneSync(Uint8List gray, RibbonPlaneSpec spec) =>
      _execEncodeSPlane(libraryPath, gray, spec);

  @override
  Future<Uint8List> encodeSPlane(Uint8List gray, RibbonPlaneSpec spec) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeSPlane(path, gray, spec));
  }

  @override
  Uint8List encodeWPlaneSync(Uint8List gray, RibbonPlaneSpec spec) =>
      _execEncodeWPlane(libraryPath, gray, spec);

  @override
  Future<Uint8List> encodeWPlane(Uint8List gray, RibbonPlaneSpec spec) {
    final path = libraryPath;
    return Isolate.run(() => _execEncodeWPlane(path, gray, spec));
  }

  // ---- thermal ----
  @override
  ColorocketThermalEngineBackend createThermalEngine({
    ThermalOptions? options,
    Uint8List? srcIcc,
    Uint8List? dstIcc,
    Uint8List? lutBytes,
    String? lutLabel,
    IccBackend backend = IccBackend.defaultBackend,
  }) {
    return using((arena) {
      final optPtr = arena<NativeThermalOptions>();
      _applyThermalOptions(arena, bindings, optPtr, options);
      if (lutBytes != null && lutBytes.isNotEmpty) {
        if (optPtr.ref.structSize < sizeOf<NativeThermalOptions>()) {
          throw const ColorocketException(ColorocketErrorCode.config,
              'In-memory LUTs require Colorocket 2.1.0 or later');
        }
        optPtr.ref.lutBytes = _copyBytes(arena, lutBytes);
        optPtr.ref.lutLen = lutBytes.length;
        if (lutLabel != null) {
          optPtr.ref.lutLabel = lutLabel.toNativeUtf8(allocator: arena);
        }
      }

      final srcPtr = srcIcc != null && srcIcc.isNotEmpty
          ? _copyBytes(arena, srcIcc).cast<Void>()
          : nullptr;
      final dstPtr = dstIcc != null && dstIcc.isNotEmpty
          ? _copyBytes(arena, dstIcc).cast<Void>()
          : nullptr;
      final outEngine = arena<Pointer<NativeThermalEngine>>();

      final rc = bindings.thermalCreateWithBackend(
        optPtr,
        srcPtr,
        srcIcc?.length ?? 0,
        dstPtr,
        dstIcc?.length ?? 0,
        backend.value,
        outEngine,
      );
      _check(bindings, rc);

      final handle = outEngine.value;
      if (handle == nullptr) {
        throw const ColorocketException(
          ColorocketErrorCode.config,
          'colorocket_thermal_create_with_backend returned null engine',
        );
      }
      return NativeThermalEngineBackend(
        libraryPath: libraryPath,
        bindings: bindings,
        handle: handle,
      );
    });
  }
}

class NativeThermalEngineBackend
    implements ColorocketThermalEngineBackend, Finalizable {
  NativeThermalEngineBackend({
    required this.libraryPath,
    required this.bindings,
    required Pointer<NativeThermalEngine> handle,
  })  : _handle = handle,
        _finalizer = NativeFinalizer(bindings.thermalDestroyNative.cast()) {
    _finalizer.attach(this, handle.cast<Void>(), detach: this);
  }

  final String libraryPath;
  final ColorocketBindings bindings;
  final NativeFinalizer _finalizer;
  Pointer<NativeThermalEngine> _handle;
  bool _disposed = false;
  String _lastNotes = '';

  @override
  bool get isDisposed => _disposed;

  Pointer<NativeThermalEngine> _requireHandle() {
    if (_disposed || _handle == nullptr) {
      throw StateError('ColorocketThermalEngine has already been disposed');
    }
    return _handle;
  }

  @override
  ThermalSize outSize(int inWidth, int inHeight) {
    final handle = _requireHandle();
    return using((arena) {
      final outW = arena<Int32>();
      final outH = arena<Int32>();
      final rc = bindings.thermalOutSize(handle, inWidth, inHeight, outW, outH);
      _check(bindings, rc);
      return ThermalSize(width: outW.value, height: outH.value);
    });
  }

  @override
  ThermalOutput runSync(Uint8List rgb, int width, int height) {
    final handle = _requireHandle();
    final res = _execThermalRun(libraryPath, handle.address, rgb, width, height);
    _lastNotes = res.notes;
    return res;
  }

  @override
  Future<ThermalOutput> run(Uint8List rgb, int width, int height) async {
    final handle = _requireHandle();
    final path = libraryPath;
    final addr = handle.address;
    final res = await Isolate.run(
      () => _execThermalRun(path, addr, rgb, width, height),
    );
    _lastNotes = res.notes;
    return res;
  }

  @override
  ThermalOutput runExSync({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) {
    final handle = _requireHandle();
    final res = _execThermalRunEx(
      libraryPath,
      handle.address,
      pixels,
      width,
      height,
      stride,
      format.value,
    );
    _lastNotes = res.notes;
    return res;
  }

  @override
  Future<ThermalOutput> runEx({
    required Uint8List pixels,
    required int width,
    required int height,
    int stride = 0,
    PixelFormat format = PixelFormat.rgb8,
  }) async {
    final handle = _requireHandle();
    final path = libraryPath;
    final addr = handle.address;
    final fmt = format.value;
    final res = await Isolate.run(
      () => _execThermalRunEx(path, addr, pixels, width, height, stride, fmt),
    );
    _lastNotes = res.notes;
    return res;
  }

  @override
  PreviewResult previewSync(ThermalOutput output) {
    final handle = _requireHandle();
    return _execThermalPreview(
      libraryPath,
      handle.address,
      output.planes,
      output.width,
      output.height,
    );
  }

  @override
  Future<PreviewResult> preview(ThermalOutput output) {
    final handle = _requireHandle();
    final path = libraryPath;
    final addr = handle.address;
    final planes = output.planes;
    final width = output.width;
    final height = output.height;
    return Isolate.run(
      () => _execThermalPreview(path, addr, planes, width, height),
    );
  }

  @override
  String describe() {
    final handle = _requireHandle();
    final ptr = bindings.thermalDescribe(handle);
    return ptr == nullptr ? '' : ptr.toDartString();
  }

  @override
  String notes() {
    final handle = _requireHandle();
    final ptr = bindings.thermalNotes(handle);
    final current = ptr == nullptr ? '' : ptr.toDartString();
    return current.isNotEmpty ? current : _lastNotes;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _finalizer.detach(this);
    if (_handle != nullptr) {
      bindings.thermalDestroy(_handle);
      _handle = nullptr;
    }
  }
}

String? _currentHostTargetId() {
  switch (Abi.current()) {
    case Abi.linuxX64:
      return 'linux-x86_64';
    case Abi.linuxArm64:
      return 'linux-aarch64';
    case Abi.linuxArm:
      return 'linux-armv7';
    case Abi.macosArm64:
    case Abi.macosX64:
      return 'macos-universal';
    case Abi.windowsX64:
      return 'windows-x86_64';
    case Abi.windowsArm64:
      return 'windows-aarch64';
    case Abi.windowsIA32:
      return 'windows-x86';
    case Abi.androidArm64:
      return 'android-arm64-v8a';
    case Abi.androidArm:
      return 'android-armeabi-v7a';
    case Abi.androidX64:
      return 'android-x86_64';
    case Abi.androidIA32:
      return 'android-x86';
    default:
      return null;
  }
}

List<String> _hookCacheAndBundleCandidates({
  required String version,
  required String variant,
  required Map<String, String> env,
}) {
  final sep = Platform.isWindows ? r'\' : '/';
  final libName = ColorocketRegistry.libraryFileName(
    operatingSystem: Platform.operatingSystem,
  );
  final out = <String>[];

  // 1. Verified cache populated by `hook/build.dart`
  final targetId = _currentHostTargetId();
  if (targetId != null) {
    final override = env[ColorocketRegistry.envCacheDir]?.trim();
    final String cacheRoot;
    if (override != null && override.isNotEmpty) {
      cacheRoot = override;
    } else if (Platform.isMacOS) {
      final home = env['HOME'] ?? '.';
      cacheRoot = '$home/Library/Caches/colorocket';
    } else if (Platform.isWindows) {
      final localAppData = env['LOCALAPPDATA'] ?? env['USERPROFILE'] ?? '.';
      cacheRoot = '$localAppData\\colorocket\\cache';
    } else {
      final home = env['HOME'] ?? '.';
      cacheRoot = '$home/.cache/colorocket';
    }
    final cleanRoot = cacheRoot.endsWith('/') || cacheRoot.endsWith(r'\')
        ? cacheRoot.substring(0, cacheRoot.length - 1)
        : cacheRoot;
    final cachedPath = '$cleanRoot${sep}v$version$sep$variant$sep$targetId$sep$libName';
    if (File(cachedPath).existsSync()) {
      out.add(cachedPath);
    }
  }

  // 2. Sibling bundle directories next to the executable (Flutter desktop / CLI)
  final exeDir = File(Platform.resolvedExecutable).parent.path;
  for (final rel in <String>[
    '$exeDir${sep}lib$sep$libName',
    '$exeDir$sep$libName',
    if (Platform.isMacOS) '$exeDir/../Frameworks/$libName',
  ]) {
    if (File(rel).existsSync()) {
      out.add(rel);
    }
  }

  return out;
}

ColorocketBackend openBackend({
  String? registry,
  String? variant,
  String? version,
  String? libraryPath,
  String? wasmUrl,
  Object? wasmModule,
}) {
  final env = Platform.environment;
  final resolvedRegistry = ColorocketRegistry.resolveRegistryUrl(
    registry: registry,
    environment: env,
  );
  final resolvedVersion = ColorocketRegistry.resolveVersion(
    version: version,
    environment: env,
  );
  final resolvedVariant = ColorocketRegistry.resolveVariant(
    variant: variant,
    environment: env,
  );

  final baseCandidates = ColorocketRegistry.candidateLibraryPaths(
    operatingSystem: Platform.operatingSystem,
    libraryPath: libraryPath,
    variant: resolvedVariant,
    environment: env,
  );
  final hookCandidates = _hookCacheAndBundleCandidates(
    version: resolvedVersion,
    variant: resolvedVariant,
    env: env,
  );
  final candidates = <String>[];
  // Insert verified hook cache / bundle paths right before the bare linker name
  // so explicit libraryPath / COLOROCKET_LIB_PATH / COLOROCKET_LIB_DIR still win.
  final libName = ColorocketRegistry.libraryFileName(
    operatingSystem: Platform.operatingSystem,
  );
  for (final c in baseCandidates) {
    if (c == libName) {
      for (final h in hookCandidates) {
        if (!candidates.contains(h)) candidates.add(h);
      }
    }
    if (!candidates.contains(c)) candidates.add(c);
  }
  for (final h in hookCandidates) {
    if (!candidates.contains(h)) candidates.add(h);
  }

  final errors = <String>[];
  for (final candidate in candidates) {
    try {
      final bindings = _bindingsForPath(candidate);
      final config = ColorocketConfig(
        registry: resolvedRegistry,
        version: resolvedVersion,
        variant: resolvedVariant,
        libraryPath: candidate,
      );
      return NativeColorocketBackend(
        config: config,
        libraryPath: candidate,
        bindings: bindings,
      );
    } catch (e) {
      errors.add('$candidate ($e)');
    }
  }

  throw ColorocketException(
    ColorocketErrorCode.io,
    'Failed to load Colorocket native library (variant=$resolvedVariant, '
    'registry=$resolvedRegistry, version=$resolvedVersion). '
    'Tried: ${errors.join('; ')}. '
    'Set COLOROCKET_LIB_PATH or COLOROCKET_LIB_DIR, or pass libraryPath to Colorocket.open().',
  );
}
