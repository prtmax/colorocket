export declare const DEFAULT_REGISTRY: "https://github.com/prtmax/colorocket/releases/download";
export declare const DEFAULT_NATIVE_VERSION: "2.0.2";
export declare const DEFAULT_VERSION: "2.0.2";
export declare const DEFAULT_VARIANT: "moxcms";

export type ColorocketVariant = "moxcms" | "lcms2" | "dual";
export declare function resolveRegistry(registry?: string): string;
export declare function resolveVariant(variant?: string): ColorocketVariant;
export declare function resolveVersion(version?: string): string;

export declare const ColorocketErrorCode: {
  readonly Ok: 0;
  readonly Arg: 1;
  readonly Buffer: 2;
  readonly Config: 3;
  readonly Run: 4;
  readonly Io: 5;
  readonly Codec: 6;
};
export type ColorocketErrorCode = (typeof ColorocketErrorCode)[keyof typeof ColorocketErrorCode];

export declare const PixelFormat: {
  readonly RGB8: 0;
  readonly RGBA8: 1;
  readonly BGRA8: 2;
  readonly RGBX8: 3;
};
export type PixelFormat = (typeof PixelFormat)[keyof typeof PixelFormat];

export declare const IccBackend: {
  readonly Default: 0;
  readonly Moxcms: 1;
  readonly Lcms2: 2;
};
export type IccBackend = (typeof IccBackend)[keyof typeof IccBackend];

export declare const IccIntent: {
  readonly Perceptual: 0;
  readonly RelativeColorimetric: 1;
  readonly Saturation: 2;
  readonly AbsoluteColorimetric: 3;
};
export type IccIntent = (typeof IccIntent)[keyof typeof IccIntent];

export type RenderingIntent = IccIntent;

export declare const BlackMode: {
  readonly Fold: 0;
  readonly Drop: 1;
};
export type BlackMode = (typeof BlackMode)[keyof typeof BlackMode];

export declare const FitBasis: {
  readonly Height: 0;
  readonly Width: 1;
};
export type FitBasis = (typeof FitBasis)[keyof typeof FitBasis];

export declare const ThermalMode: {
  readonly Additive: 0;
  readonly Relative: 1;
};
export type ThermalMode = (typeof ThermalMode)[keyof typeof ThermalMode];

export declare const DitherAlgorithm: {
  readonly Threshold: 0;
  readonly FloydSteinberg: 1;
  readonly VendorRgbLut: 2;
  readonly VendorMonoSerpentine: 3;
  readonly Bayer8x8Inkjet: 4;
  readonly Bayer8x8Sublimation: 5;
  readonly TextLineEnhance: 6;
};
export type DitherAlgorithm = (typeof DitherAlgorithm)[keyof typeof DitherAlgorithm];

export declare const T82Options: {
  readonly None: 0;
  readonly Tpbon: 8;
  readonly Lrltwo: 64;
  readonly Default: 72;
};
export type T82Options = number;

export interface CmykPlanes {
  c: Uint8Array;
  m: Uint8Array;
  y: Uint8Array;
  k: Uint8Array;
  width: number;
  height: number;
}

export interface CmyPlanes {
  c: Uint8Array;
  m: Uint8Array;
  y: Uint8Array;
  width: number;
  height: number;
}

export interface YmcPlanes {
  y: Uint8Array;
  m: Uint8Array;
  c: Uint8Array;
  width: number;
  height: number;
}

export interface PackedBitPlane {
  packedBits: Uint8Array;
  alignedWidth: number;
  stride: number;
  rows: number;
  dotCount: number;
}

export interface CanvasRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface CanvasGeometryRequest {
  paperWidthMm: number;
  paperHeightMm: number;
  dpiX: number;
  dpiY: number;
  borderless?: boolean;
  nup?: number;
  srcWidth?: number | null;
  srcHeight?: number | null;
  roundPageDims?: boolean;
}

export interface CanvasGeometry {
  pageWidthPx: number;
  pageHeightPx: number;
  alignedWidthPx: number;
  canvasWidthPx: number;
  canvasHeightPx: number;
  nupCols: number;
  nupRows: number;
  nupSlots: number;
  printableRect: CanvasRect;
  slotRects: CanvasRect[];
  rotateSource: boolean;
}

export interface RibbonPlaneSpec {
  printSide: number;
  width: number;
  height: number;
  ribbonType: number;
  printMode: number;
  halfOffset?: number;
}

export interface ThermalOptions {
  frameWidth?: number;
  frameHeight?: number;
  fitEnabled?: boolean;
  fitBasis?: FitBasis;
  rotateLandscape?: boolean;
  paperRgb?: [number, number, number];
  sharpenEnabled?: boolean;
  sharpenAmount?: number;
  sharpenSigma?: number;
  sharpenRadius?: number;
  sharpenThreshold?: number;
  intent?: IccIntent;
  blackPointCompensation?: boolean;
  noPrecalc?: boolean;
  blackMode?: BlackMode;
  blackWeight?: [number, number, number];
  lutEnabled?: boolean;
  channelOrder?: [number, number, number];
  thermalEnabled?: [boolean, boolean, boolean];
  thermalMode?: [ThermalMode, ThermalMode, ThermalMode];
}

export interface WasmPackedBitPlane {
  readonly packed_bits: Uint8Array;
  readonly aligned_width: number;
  readonly stride: number;
  readonly rows: number;
  readonly dot_count: number;
  free?: () => void;
}

/**
 * Exact shape of the `wasm-bindgen` module exported by `colorocket-wasm` (`colorocket_wasm.wasm`).
 */
export interface ColorocketWasmExports {
  default?: (moduleOrPath?: unknown) => Promise<unknown>;
  version(): string;
  iccTransformRgba(
    srcIcc: Uint8Array,
    dstIcc: Uint8Array,
    rgbaIn: Uint8Array,
    w: number,
    h: number,
    intent: number,
    bpc: boolean
  ): Uint8Array;
  iccCmyToSrgbPreview(
    dstIcc: Uint8Array,
    c: Uint8Array,
    m: Uint8Array,
    y: Uint8Array,
    w: number,
    h: number
  ): Uint8Array;
  rgbaToRgbWhite(rgbaIn: Uint8Array, pixelCount: number): Uint8Array;
  rgbToCmykPlanes(rgbIn: Uint8Array, w: number, h: number): Uint8Array;
  rgbToCmyPlanes(rgbIn: Uint8Array, w: number, h: number): Uint8Array;
  rgbToMonoDarkness(rgbIn: Uint8Array, w: number, h: number): Uint8Array;
  dither(
    algo: number,
    buf: Uint8Array,
    w: number,
    h: number,
    channels: number,
    threshold: number
  ): Uint8Array;
  ditherStrip(
    algo: number,
    buf: Uint8Array,
    w: number,
    rows: number,
    hasNextRow: boolean,
    channels: number,
    threshold: number,
    rowOffset: number,
    carryErrRow: Int32Array
  ): Uint8Array;
  verticalLineBeautify(rgba: Uint8Array, w: number, h: number): Uint8Array;
  packBitsMsb(
    channel: Uint8Array,
    w: number,
    rows: number,
    threshold: number
  ): WasmPackedBitPlane;
  unpackBitsMsb(
    packedBits: Uint8Array,
    alignedWidth: number,
    stride: number,
    rows: number,
    width: number
  ): Uint8Array;
  t82EncodeBand(
    packedBits: Uint8Array,
    alignedWidth: number,
    rows: number,
    options: number
  ): Uint8Array;
  t82DecodeBand(
    jbigPayload: Uint8Array,
    alignedWidth: number,
    rows: number,
    options: number
  ): Uint8Array;
  lzo1xCompress(input: Uint8Array): Uint8Array;
  lzo1xDecompress(input: Uint8Array, expectedLen: number): Uint8Array;
  computeCanvasGeometry(reqJson: string): string;
  sublimationEncodeYmc(rgba: Uint8Array, w: number, h: number): Uint8Array;
  sublimationEncodeKPlane(gray: Uint8Array, w: number, h: number): Uint8Array;
  sublimationEncodeOPlane(
    printSide: number,
    width: number,
    height: number,
    ribbonType: number,
    printMode: number,
    halfOffset: number
  ): Uint8Array;
  sublimationEncodeSPlane(
    gray: Uint8Array,
    printSide: number,
    width: number,
    height: number,
    ribbonType: number,
    printMode: number,
    halfOffset: number
  ): Uint8Array;
  sublimationEncodeWPlane(
    gray: Uint8Array,
    printSide: number,
    width: number,
    height: number,
    ribbonType: number,
    printMode: number,
    halfOffset: number
  ): Uint8Array;
  thermalConvertRgba(
    pixels: Uint8Array,
    w: number,
    h: number,
    stride: number,
    format: number,
    dstIcc: Uint8Array,
    optionsJson: string
  ): Uint8Array;
}

export interface ColorocketInitOptions {
  /** Pre-imported `wasm-bindgen` JS glue module. */
  wasmModule?: ColorocketWasmExports;
  /** URL, Response, BufferSource, or WebAssembly.Module for `colorocket_wasm.wasm`. */
  wasmUrl?: string | URL | Response | BufferSource | WebAssembly.Module;
  /** URL of the `wasm-bindgen` JS glue file when `wasmModule` is not passed directly. */
  jsUrl?: string;
  /** Release registry base URL (overrides `COLOROCKET_REGISTRY` env var). */
  registry?: string;
  /** Release version string (default `"2.0.2"`). */
  version?: string;
}

export declare class ColorNamespace {
  iccTransformRgba(
    srcIcc: Uint8Array | null | undefined,
    dstIcc: Uint8Array,
    rgbaIn: Uint8Array,
    width: number,
    height: number,
    intent?: IccIntent,
    bpc?: boolean
  ): Uint8Array;
  cmyToSrgbPreview(
    dstIcc: Uint8Array | null | undefined,
    c: Uint8Array,
    m: Uint8Array,
    y: Uint8Array,
    width: number,
    height: number
  ): Uint8Array;
}

export declare class ImageNamespace {
  rgbaToRgbWhite(rgbaIn: Uint8Array, pixelCount: number): Uint8Array;
  rgbToCmykPlanes(rgbIn: Uint8Array, width: number, height: number): CmykPlanes;
  rgbToCmyPlanes(rgbIn: Uint8Array, width: number, height: number): CmyPlanes;
  rgbToMonoDarkness(rgbIn: Uint8Array, width: number, height: number): Uint8Array;
  verticalLineBeautify(rgbaIn: Uint8Array, width: number, height: number): Uint8Array;
  computeCanvasGeometry(request: CanvasGeometryRequest): CanvasGeometry;
}

export declare class HalftoneNamespace {
  dither(
    algo: DitherAlgorithm,
    bufIn: Uint8Array,
    width: number,
    height: number,
    channels: number,
    threshold?: number
  ): Uint8Array;
  ditherStrip(
    algo: DitherAlgorithm,
    bufIn: Uint8Array,
    width: number,
    rows: number,
    hasNextRow: boolean,
    channels: number,
    threshold?: number,
    rowOffset?: number,
    carryErrRow?: Int32Array
  ): Uint8Array;
  packBitsMsb(
    channelIn: Uint8Array,
    width: number,
    rows: number,
    threshold?: number
  ): PackedBitPlane;
  unpackBitsMsb(plane: PackedBitPlane, width: number): Uint8Array;
}

export declare class CodecNamespace {
  t82EncodeBand(
    packedBits: Uint8Array,
    alignedWidth: number,
    rows: number,
    options?: T82Options
  ): Uint8Array;
  t82DecodeBand(
    jbigPayload: Uint8Array,
    alignedWidth: number,
    rows: number,
    options?: T82Options
  ): Uint8Array;
  lzo1xCompress(input: Uint8Array): Uint8Array;
  lzo1xDecompress(input: Uint8Array, expectedLen: number): Uint8Array;
}

export declare class SublimationNamespace {
  encodeYmc(rgba: Uint8Array, width: number, height: number): YmcPlanes;
  encodeKPlane(gray: Uint8Array, width: number, height: number): Uint8Array;
  encodeOPlane(spec: RibbonPlaneSpec): Uint8Array;
  encodeSPlane(gray: Uint8Array, spec: RibbonPlaneSpec): Uint8Array;
  encodeWPlane(gray: Uint8Array, spec: RibbonPlaneSpec): Uint8Array;
}

export declare class ColorocketThermalEngine {
  run(rgb: Uint8Array, width: number, height: number): Uint8Array;
  runEx(
    pixels: Uint8Array,
    width: number,
    height: number,
    stride?: number,
    format?: PixelFormat
  ): Uint8Array;
}

export declare class ThermalNamespace {
  convertRgba(
    pixels: Uint8Array,
    width: number,
    height: number,
    dstIcc: Uint8Array,
    options?: ThermalOptions,
    stride?: number,
    format?: PixelFormat
  ): Uint8Array;
  createEngine(dstIcc: Uint8Array, options?: ThermalOptions): ColorocketThermalEngine;
}

export declare class Colorocket {
  readonly color: ColorNamespace;
  readonly image: ImageNamespace;
  readonly halftone: HalftoneNamespace;
  readonly codec: CodecNamespace;
  readonly sublimation: SublimationNamespace;
  readonly thermal: ThermalNamespace;

  constructor(exports: ColorocketWasmExports);
  static init(options?: ColorocketInitOptions): Promise<Colorocket>;
  version(): string;
}

export declare function resolveRegistry(registry?: string): string;
export declare function wasmArtifactUrl(version?: string, registry?: string): string;
export declare function wasmBinaryUrl(version?: string, registry?: string): string;

export interface ColorocketNodeInitOptions extends ColorocketInitOptions {
  /** Explicit path to `libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll`. */
  libPath?: string;
  /** ICC backend variant (`"moxcms"` default, `"lcms2"`, or `"dual"`). */
  variant?: ColorocketVariant;
  /** Local cache directory (overrides `COLOROCKET_CACHE_DIR`). */
  cacheDir?: string;
  /** Force WASM backend even on Node.js. */
  preferWasm?: boolean;
}

export declare function nativeArtifactUrl(
  version?: string,
  platform?: string,
  arch?: string,
  variant?: string,
  registry?: string
): string;

export declare function ensureNativeLibrary(options?: {
  version?: string;
  variant?: string;
  registry?: string;
  cacheDir?: string;
  verifySha256?: boolean;
}): Promise<string>;
