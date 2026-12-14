import type {
  CanvasGeometry,
  CanvasGeometryRequest,
  CmyPlanes,
  CmykPlanes,
  ColorocketInitOptions,
  ColorocketWasmExports,
  PackedBitPlane,
  RibbonPlaneSpec,
  ThermalOptions,
  YmcPlanes,
} from "../index.d.ts";

export const DEFAULT_REGISTRY = "https://github.com/prtmax/colorocket/releases/download" as const;
export const DEFAULT_NATIVE_VERSION = "2.0.1" as const;
export const DEFAULT_VERSION = DEFAULT_NATIVE_VERSION;
export const DEFAULT_VARIANT = "moxcms" as const;

export const ColorocketErrorCode = {
  Ok: 0,
  Arg: 1,
  Buffer: 2,
  Config: 3,
  Run: 4,
  Io: 5,
  Codec: 6,
} as const;

export const PixelFormat = {
  RGB8: 0,
  RGBA8: 1,
  BGRA8: 2,
  RGBX8: 3,
} as const;

export const IccBackend = {
  Default: 0,
  Moxcms: 1,
  Lcms2: 2,
} as const;

export const IccIntent = {
  Perceptual: 0,
  RelativeColorimetric: 1,
  Saturation: 2,
  AbsoluteColorimetric: 3,
} as const;

export const BlackMode = {
  Fold: 0,
  Drop: 1,
} as const;

export const FitBasis = {
  Height: 0,
  Width: 1,
} as const;

export const ThermalMode = {
  Additive: 0,
  Relative: 1,
} as const;

export const DitherAlgorithm = {
  Threshold: 0,
  FloydSteinberg: 1,
  VendorRgbLut: 2,
  VendorMonoSerpentine: 3,
  Bayer8x8Inkjet: 4,
  Bayer8x8Sublimation: 5,
  TextLineEnhance: 6,
} as const;

export const T82Options = {
  None: 0,
  Tpbon: 8,
  Lrltwo: 64,
  Default: 72,
} as const;

const EMPTY_U8 = new Uint8Array(0);
const EMPTY_I32 = new Int32Array(0);

function readEnv(key: string): string | undefined {
  if (typeof globalThis === "undefined") return undefined;
  const env = (globalThis as { process?: { env?: Record<string, string | undefined> } }).process?.env;
  const val = env?.[key];
  return typeof val === "string" && val.trim().length > 0 ? val.trim() : undefined;
}

/** Resolves the release registry base URL (explicit > `COLOROCKET_REGISTRY` env > default GitHub Releases). */
export function resolveRegistry(registry?: string): string {
  const base = (registry && registry.trim()) || readEnv("COLOROCKET_REGISTRY") || DEFAULT_REGISTRY;
  return base.replace(/\/+$/, "");
}

/** Resolves the ICC variant (`explicit` > `COLOROCKET_VARIANT` env > `"moxcms"`). */
export function resolveVariant(variant?: string): "moxcms" | "lcms2" | "dual" {
  const raw = ((variant && variant.trim()) || readEnv("COLOROCKET_VARIANT") || DEFAULT_VARIANT).toLowerCase();
  if (raw === "moxcms" || raw === "lcms2" || raw === "dual") {
    return raw;
  }
  throw new Error(`Unsupported COLOROCKET_VARIANT "${raw}". Expected moxcms, lcms2, or dual.`);
}

/** Resolves the native release version (`explicit` > `COLOROCKET_NATIVE_VERSION` env > `DEFAULT_NATIVE_VERSION`). */
export function resolveVersion(version?: string): string {
  const raw = (version && version.trim()) || readEnv("COLOROCKET_NATIVE_VERSION") || DEFAULT_NATIVE_VERSION;
  return raw.replace(/^v/, "");
}

/** Builds the prebuilt WASM archive URL for a given release version. */
export function wasmArtifactUrl(version?: string, registry?: string): string {
  const ver = resolveVersion(version);
  return `${resolveRegistry(registry)}/v${ver}/colorocket-v${ver}-wasm-wasm32-moxcms.tar.gz`;
}

/** Builds the direct `colorocket_wasm.wasm` release asset URL for a given version. */
export function wasmBinaryUrl(version?: string, registry?: string): string {
  const ver = resolveVersion(version);
  return `${resolveRegistry(registry)}/v${ver}/colorocket_wasm.wasm`;
}

function serializeThermalOptions(options?: ThermalOptions): string {
  if (!options) return "";
  const payload: Record<string, unknown> = {};
  if (options.frameWidth !== undefined) payload.frame_width = options.frameWidth;
  if (options.frameHeight !== undefined) payload.frame_height = options.frameHeight;
  if (options.fitEnabled !== undefined) payload.fit_enabled = options.fitEnabled;
  if (options.fitBasis !== undefined) payload.fit_basis = options.fitBasis;
  if (options.rotateLandscape !== undefined) payload.rotate_landscape = options.rotateLandscape;
  if (options.paperRgb !== undefined) payload.paper_rgb = options.paperRgb;
  if (options.sharpenEnabled !== undefined) payload.sharpen_enabled = options.sharpenEnabled;
  if (options.sharpenAmount !== undefined) payload.sharpen_amount = options.sharpenAmount;
  if (options.sharpenSigma !== undefined) payload.sharpen_sigma = options.sharpenSigma;
  if (options.sharpenRadius !== undefined) payload.sharpen_radius = options.sharpenRadius;
  if (options.sharpenThreshold !== undefined) payload.sharpen_threshold = options.sharpenThreshold;
  if (options.intent !== undefined) payload.intent = options.intent;
  if (options.blackPointCompensation !== undefined) {
    payload.black_point_compensation = options.blackPointCompensation;
  }
  if (options.noPrecalc !== undefined) payload.no_precalc = options.noPrecalc;
  if (options.blackMode !== undefined) payload.black_mode = options.blackMode;
  if (options.blackWeight !== undefined) payload.black_weight = options.blackWeight;
  if (options.lutEnabled !== undefined) payload.lut_enabled = options.lutEnabled;
  if (options.channelOrder !== undefined) payload.channel_order = options.channelOrder;
  if (options.thermalEnabled !== undefined) payload.thermal_enabled = options.thermalEnabled;
  if (options.thermalMode !== undefined) payload.thermal_mode = options.thermalMode;
  return JSON.stringify(payload);
}

// 1. Color Namespace
export class ColorNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  iccTransformRgba(
    srcIcc: Uint8Array | null | undefined,
    dstIcc: Uint8Array,
    rgbaIn: Uint8Array,
    width: number,
    height: number,
    intent: number = IccIntent.Perceptual,
    bpc: boolean = true
  ): Uint8Array {
    return this.mod.iccTransformRgba(
      srcIcc ?? EMPTY_U8,
      dstIcc,
      rgbaIn,
      width,
      height,
      intent,
      bpc
    );
  }

  cmyToSrgbPreview(
    dstIcc: Uint8Array | null | undefined,
    c: Uint8Array,
    m: Uint8Array,
    y: Uint8Array,
    width: number,
    height: number
  ): Uint8Array {
    return this.mod.iccCmyToSrgbPreview(dstIcc ?? EMPTY_U8, c, m, y, width, height);
  }
}

// 2. Image Namespace
export class ImageNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  rgbaToRgbWhite(rgbaIn: Uint8Array, pixelCount: number): Uint8Array {
    return this.mod.rgbaToRgbWhite(rgbaIn, pixelCount);
  }

  rgbToCmykPlanes(rgbIn: Uint8Array, width: number, height: number): CmykPlanes {
    const flat = this.mod.rgbToCmykPlanes(rgbIn, width, height);
    const n = width * height;
    return {
      c: flat.subarray(0, n),
      m: flat.subarray(n, n * 2),
      y: flat.subarray(n * 2, n * 3),
      k: flat.subarray(n * 3, n * 4),
      width,
      height,
    };
  }

  rgbToCmyPlanes(rgbIn: Uint8Array, width: number, height: number): CmyPlanes {
    const flat = this.mod.rgbToCmyPlanes(rgbIn, width, height);
    const n = width * height;
    return {
      c: flat.subarray(0, n),
      m: flat.subarray(n, n * 2),
      y: flat.subarray(n * 2, n * 3),
      width,
      height,
    };
  }

  rgbToMonoDarkness(rgbIn: Uint8Array, width: number, height: number): Uint8Array {
    return this.mod.rgbToMonoDarkness(rgbIn, width, height);
  }

  verticalLineBeautify(rgbaIn: Uint8Array, width: number, height: number): Uint8Array {
    return this.mod.verticalLineBeautify(rgbaIn, width, height);
  }

  computeCanvasGeometry(request: CanvasGeometryRequest): CanvasGeometry {
    const reqJson = JSON.stringify({
      paper_width_mm: request.paperWidthMm,
      paper_height_mm: request.paperHeightMm,
      dpi_x: request.dpiX,
      dpi_y: request.dpiY,
      borderless: request.borderless ?? false,
      nup: request.nup ?? 1,
      src_width: request.srcWidth ?? null,
      src_height: request.srcHeight ?? null,
      round_page_dims: request.roundPageDims ?? false,
    });
    const raw = JSON.parse(this.mod.computeCanvasGeometry(reqJson)) as {
      page_width_px: number;
      page_height_px: number;
      aligned_width_px: number;
      canvas_width_px: number;
      canvas_height_px: number;
      nup_cols: number;
      nup_rows: number;
      nup_slots: number;
      printable_rect: { x: number; y: number; width: number; height: number };
      slot_rects: Array<{ x: number; y: number; width: number; height: number }>;
      rotate_source: boolean;
    };
    return {
      pageWidthPx: raw.page_width_px,
      pageHeightPx: raw.page_height_px,
      alignedWidthPx: raw.aligned_width_px,
      canvasWidthPx: raw.canvas_width_px,
      canvasHeightPx: raw.canvas_height_px,
      nupCols: raw.nup_cols,
      nupRows: raw.nup_rows,
      nupSlots: raw.nup_slots,
      printableRect: raw.printable_rect,
      slotRects: raw.slot_rects,
      rotateSource: raw.rotate_source,
    };
  }
}

// 3. Halftone Namespace
export class HalftoneNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  dither(
    algo: number,
    bufIn: Uint8Array,
    width: number,
    height: number,
    channels: number,
    threshold: number = 128
  ): Uint8Array {
    return this.mod.dither(algo, bufIn, width, height, channels, threshold);
  }

  ditherStrip(
    algo: number,
    bufIn: Uint8Array,
    width: number,
    rows: number,
    hasNextRow: boolean,
    channels: number,
    threshold: number = 128,
    rowOffset: number = 0,
    carryErrRow: Int32Array = EMPTY_I32
  ): Uint8Array {
    return this.mod.ditherStrip(
      algo,
      bufIn,
      width,
      rows,
      hasNextRow,
      channels,
      threshold,
      rowOffset,
      carryErrRow
    );
  }

  packBitsMsb(
    channelIn: Uint8Array,
    width: number,
    rows: number,
    threshold: number = 128
  ): PackedBitPlane {
    const raw = this.mod.packBitsMsb(channelIn, width, rows, threshold);
    try {
      return {
        packedBits: new Uint8Array(raw.packed_bits),
        alignedWidth: raw.aligned_width,
        stride: raw.stride,
        rows: raw.rows,
        dotCount: raw.dot_count,
      };
    } finally {
      raw.free?.();
    }
  }

  unpackBitsMsb(plane: PackedBitPlane, width: number): Uint8Array {
    return this.mod.unpackBitsMsb(
      plane.packedBits,
      plane.alignedWidth,
      plane.stride,
      plane.rows,
      width
    );
  }
}

// 4. Codec Namespace
export class CodecNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  t82EncodeBand(
    packedBits: Uint8Array,
    alignedWidth: number,
    rows: number,
    options: number = T82Options.Default
  ): Uint8Array {
    return this.mod.t82EncodeBand(packedBits, alignedWidth, rows, options);
  }

  t82DecodeBand(
    jbigPayload: Uint8Array,
    alignedWidth: number,
    rows: number,
    options: number = T82Options.Default
  ): Uint8Array {
    return this.mod.t82DecodeBand(jbigPayload, alignedWidth, rows, options);
  }

  lzo1xCompress(input: Uint8Array): Uint8Array {
    return this.mod.lzo1xCompress(input);
  }

  lzo1xDecompress(input: Uint8Array, expectedLen: number): Uint8Array {
    return this.mod.lzo1xDecompress(input, expectedLen);
  }
}

// 5. Sublimation Namespace
export class SublimationNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  encodeYmc(rgba: Uint8Array, width: number, height: number): YmcPlanes {
    const flat = this.mod.sublimationEncodeYmc(rgba, width, height);
    const n = width * height;
    return {
      y: flat.subarray(0, n),
      m: flat.subarray(n, n * 2),
      c: flat.subarray(n * 2, n * 3),
      width,
      height,
    };
  }

  encodeKPlane(gray: Uint8Array, width: number, height: number): Uint8Array {
    return this.mod.sublimationEncodeKPlane(gray, width, height);
  }

  encodeOPlane(spec: RibbonPlaneSpec): Uint8Array {
    return this.mod.sublimationEncodeOPlane(
      spec.printSide,
      spec.width,
      spec.height,
      spec.ribbonType,
      spec.printMode,
      spec.halfOffset ?? 0
    );
  }

  encodeSPlane(gray: Uint8Array, spec: RibbonPlaneSpec): Uint8Array {
    return this.mod.sublimationEncodeSPlane(
      gray,
      spec.printSide,
      spec.width,
      spec.height,
      spec.ribbonType,
      spec.printMode,
      spec.halfOffset ?? 0
    );
  }

  encodeWPlane(gray: Uint8Array, spec: RibbonPlaneSpec): Uint8Array {
    return this.mod.sublimationEncodeWPlane(
      gray,
      spec.printSide,
      spec.width,
      spec.height,
      spec.ribbonType,
      spec.printMode,
      spec.halfOffset ?? 0
    );
  }
}

// 6. Thermal Namespace
export class ColorocketThermalEngine {
  private readonly mod: ColorocketWasmExports;
  private readonly dstIcc: Uint8Array;
  private readonly optionsJson: string;

  constructor(mod: ColorocketWasmExports, dstIcc: Uint8Array, options?: ThermalOptions) {
    this.mod = mod;
    this.dstIcc = dstIcc;
    this.optionsJson = serializeThermalOptions(options);
  }

  run(rgb: Uint8Array, width: number, height: number): Uint8Array {
    return this.mod.thermalConvertRgba(
      rgb,
      width,
      height,
      0,
      PixelFormat.RGB8,
      this.dstIcc,
      this.optionsJson
    );
  }

  runEx(
    pixels: Uint8Array,
    width: number,
    height: number,
    stride: number = 0,
    format: number = PixelFormat.RGBA8
  ): Uint8Array {
    return this.mod.thermalConvertRgba(
      pixels,
      width,
      height,
      stride,
      format,
      this.dstIcc,
      this.optionsJson
    );
  }
}

export class ThermalNamespace {
  private readonly mod: ColorocketWasmExports;

  constructor(mod: ColorocketWasmExports) {
    this.mod = mod;
  }

  convertRgba(
    pixels: Uint8Array,
    width: number,
    height: number,
    dstIcc: Uint8Array,
    options?: ThermalOptions,
    stride: number = 0,
    format: number = PixelFormat.RGBA8
  ): Uint8Array {
    return this.mod.thermalConvertRgba(
      pixels,
      width,
      height,
      stride,
      format,
      dstIcc,
      serializeThermalOptions(options)
    );
  }

  createEngine(dstIcc: Uint8Array, options?: ThermalOptions): ColorocketThermalEngine {
    return new ColorocketThermalEngine(this.mod, dstIcc, options);
  }
}

/**
 * Unified root handle for the `colorocket` v2.0 WASM SDK.
 */
export class Colorocket {
  private readonly mod: ColorocketWasmExports;

  readonly color: ColorNamespace;
  readonly image: ImageNamespace;
  readonly halftone: HalftoneNamespace;
  readonly codec: CodecNamespace;
  readonly sublimation: SublimationNamespace;
  readonly thermal: ThermalNamespace;

  constructor(exports: ColorocketWasmExports) {
    this.mod = exports;
    this.color = new ColorNamespace(exports);
    this.image = new ImageNamespace(exports);
    this.halftone = new HalftoneNamespace(exports);
    this.codec = new CodecNamespace(exports);
    this.sublimation = new SublimationNamespace(exports);
    this.thermal = new ThermalNamespace(exports);
  }

  /**
   * Initializes `colorocket_wasm.wasm` and returns a unified `Colorocket` instance.
   */
  static async init(options: ColorocketInitOptions = {}): Promise<Colorocket> {
    const version = options.version ?? DEFAULT_VERSION;
    const wasmInput = options.wasmUrl ?? wasmBinaryUrl(version, options.registry);
    let mod = options.wasmModule;

    if (!mod) {
      const jsUrl =
        options.jsUrl ??
        (typeof wasmInput === "string"
          ? wasmInput.replace(/\.wasm(\?.*)?$/, ".js$1")
          : wasmInput instanceof URL
            ? wasmInput.toString().replace(/\.wasm(\?.*)?$/, ".js$1")
            : undefined);
      if (!jsUrl) {
        throw new Error(
          "Colorocket.init requires either `wasmModule`, `jsUrl`, or a string/URL `wasmUrl`."
        );
      }
      mod = (await import(/* @vite-ignore */ jsUrl)) as ColorocketWasmExports;
    }

    if (typeof mod.default === "function") {
      await mod.default(wasmInput);
    }
    return new Colorocket(mod);
  }

  /** Returns the library version string compiled into `colorocket_wasm.wasm`. */
  version(): string {
    return this.mod.version();
  }
}
