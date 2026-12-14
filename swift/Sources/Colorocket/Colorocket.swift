import CColorocket
import Foundation

// MARK: - Error & Enums

public enum ColorocketError: Error, LocalizedError, Equatable {
    case invalidArgument(String)
    case bufferTooSmall(String)
    case configuration(String)
    case runtime(String)
    case io(String)
    case codec(String)
    case unknown(Int32, String)

    public var errorDescription: String? {
        switch self {
        case .invalidArgument(let msg),
             .bufferTooSmall(let msg),
             .configuration(let msg),
             .runtime(let msg),
             .io(let msg),
             .codec(let msg),
             .unknown(_, let msg):
            return msg
        }
    }

    internal static func fromCode(_ code: Int32) -> ColorocketError {
        let msg = Colorocket.lastError()
        switch code {
        case COLOROCKET_E_ARG:
            return .invalidArgument(msg)
        case COLOROCKET_E_BUFFER:
            return .bufferTooSmall(msg)
        case COLOROCKET_E_CONFIG:
            return .configuration(msg)
        case COLOROCKET_E_RUN:
            return .runtime(msg)
        case COLOROCKET_E_IO:
            return .io(msg)
        case COLOROCKET_E_CODEC:
            return .codec(msg)
        default:
            return .unknown(code, msg)
        }
    }
}

public enum PixelFormat: Int32, Equatable {
    case rgb8 = 0
    case rgba8 = 1
    case bgra8 = 2
    case rgbx8 = 3
}

public enum IccBackend: Int32, Equatable {
    case `default` = 0
    case moxcms = 1
    case lcms2 = 2
}

public enum IccIntent: Int32, Equatable {
    case perceptual = 0
    case relativeColorimetric = 1
    case saturation = 2
    case absoluteColorimetric = 3
}

public typealias RenderingIntent = IccIntent

public enum BlackMode: Int32, Equatable {
    case fold = 0
    case drop = 1
}

public enum FitBasis: Int32, Equatable {
    case height = 0
    case width = 1
}

public enum ThermalMode: Int32, Equatable {
    case additive = 0
    case relative = 1
}

public enum DitherAlgorithm: Int32, Equatable {
    case threshold = 0
    case floydSteinberg = 1
    case vendorRgbLut = 2
    case vendorMonoSerpentine = 3
    case bayer8x8Inkjet = 4
    case bayer8x8Sublimation = 5
    case textLineEnhance = 6
}

public struct T82Options: OptionSet, Equatable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let tpbon = T82Options(rawValue: UInt32(COLOROCKET_T82_TPBON))
    public static let lrltwo = T82Options(rawValue: UInt32(COLOROCKET_T82_LRLTWO))
    public static let `default` = T82Options(rawValue: UInt32(COLOROCKET_T82_DEFAULT))
}

// MARK: - Shared Data Structures

public struct ProfileInfo: Equatable {
    public let colorspace: String
    public let deviceClass: String
    public let pcs: String
    public let description: String
    public let channels: UInt32

    internal init(raw: colorocket_profile_info) {
        self.colorspace = cCharTupleToString(raw.colorspace)
        self.deviceClass = cCharTupleToString(raw.device_class)
        self.pcs = cCharTupleToString(raw.pcs)
        self.description = cCharTupleToString(raw.description)
        self.channels = raw.channels
    }
}

public struct PreviewImage: Equatable {
    public let rgb: Data
    public let width: Int
    public let height: Int
    public let method: String
}

public struct CmykPlanes: Equatable {
    public let c: Data
    public let m: Data
    public let y: Data
    public let k: Data
    public let width: Int
    public let height: Int
}

public struct CmyPlanes: Equatable {
    public let c: Data
    public let m: Data
    public let y: Data
    public let width: Int
    public let height: Int
}

public struct YmcPlanes: Equatable {
    public let y: Data
    public let m: Data
    public let c: Data
    public let width: Int
    public let height: Int
}

public struct PackedBitPlane: Equatable {
    public let packedBits: Data
    public let alignedWidth: UInt32
    public let stride: UInt32
    public let rows: UInt32
    public let dotCount: UInt32

    public init(
        packedBits: Data,
        alignedWidth: UInt32,
        stride: UInt32,
        rows: UInt32,
        dotCount: UInt32 = 0
    ) {
        self.packedBits = packedBits
        self.alignedWidth = alignedWidth
        self.stride = stride
        self.rows = rows
        self.dotCount = dotCount
    }
}

public struct CanvasRect: Equatable {
    public let x: Int32
    public let y: Int32
    public let width: Int32
    public let height: Int32

    public init(x: Int32, y: Int32, width: Int32, height: Int32) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    internal init(raw: colorocket_canvas_rect) {
        self.x = raw.x
        self.y = raw.y
        self.width = raw.width
        self.height = raw.height
    }
}

public struct CanvasGeometryRequest: Equatable {
    public var paperWidthMm: Double
    public var paperHeightMm: Double
    public var dpiX: Int32
    public var dpiY: Int32
    public var borderless: Bool
    public var nup: Int32
    public var srcWidth: Int32
    public var srcHeight: Int32
    public var roundPageDims: Bool

    public init(
        paperWidthMm: Double,
        paperHeightMm: Double,
        dpiX: Int32,
        dpiY: Int32,
        borderless: Bool = false,
        nup: Int32 = 1,
        srcWidth: Int32 = 0,
        srcHeight: Int32 = 0,
        roundPageDims: Bool = false
    ) {
        self.paperWidthMm = paperWidthMm
        self.paperHeightMm = paperHeightMm
        self.dpiX = dpiX
        self.dpiY = dpiY
        self.borderless = borderless
        self.nup = nup
        self.srcWidth = srcWidth
        self.srcHeight = srcHeight
        self.roundPageDims = roundPageDims
    }

    internal func toRaw() -> colorocket_canvas_geometry_request {
        var raw = colorocket_canvas_geometry_request()
        raw.paper_width_mm = paperWidthMm
        raw.paper_height_mm = paperHeightMm
        raw.dpi_x = dpiX
        raw.dpi_y = dpiY
        raw.borderless = borderless ? 1 : 0
        raw.nup = nup
        raw.src_width = srcWidth
        raw.src_height = srcHeight
        raw.round_page_dims = roundPageDims ? 1 : 0
        return raw
    }
}

public struct CanvasGeometry: Equatable {
    public let pageWidthPx: Int32
    public let pageHeightPx: Int32
    public let alignedWidthPx: Int32
    public let canvasWidthPx: Int32
    public let canvasHeightPx: Int32
    public let nupCols: Int32
    public let nupRows: Int32
    public let nupSlots: Int32
    public let printableRect: CanvasRect
    public let slotRects: [CanvasRect]
    public let rotateSource: Bool

    internal init(raw: colorocket_canvas_geometry) {
        self.pageWidthPx = raw.page_width_px
        self.pageHeightPx = raw.page_height_px
        self.alignedWidthPx = raw.aligned_width_px
        self.canvasWidthPx = raw.canvas_width_px
        self.canvasHeightPx = raw.canvas_height_px
        self.nupCols = raw.nup_cols
        self.nupRows = raw.nup_rows
        self.nupSlots = raw.nup_slots
        self.printableRect = CanvasRect(raw: raw.printable_rect)
        self.rotateSource = raw.rotate_source != 0

        let count = min(Int(raw.slot_count), Int(COLOROCKET_MAX_NUP_SLOTS))
        var slots: [CanvasRect] = []
        slots.reserveCapacity(count)
        withUnsafeBytes(of: raw.slot_rects) { rawBuf in
            let ptr = rawBuf.bindMemory(to: colorocket_canvas_rect.self)
            for i in 0..<count {
                slots.append(CanvasRect(raw: ptr[i]))
            }
        }
        self.slotRects = slots
    }
}

public struct RibbonPlaneSpec: Equatable {
    public var printSide: Int32
    public var width: UInt32
    public var height: UInt32
    public var ribbonType: Int32
    public var printMode: Int32
    public var halfOffset: Int32

    public init(
        printSide: Int32,
        width: UInt32,
        height: UInt32,
        ribbonType: Int32,
        printMode: Int32,
        halfOffset: Int32 = 0
    ) {
        self.printSide = printSide
        self.width = width
        self.height = height
        self.ribbonType = ribbonType
        self.printMode = printMode
        self.halfOffset = halfOffset
    }

    internal func toRaw() -> colorocket_ribbon_plane_spec {
        var raw = colorocket_ribbon_plane_spec()
        raw.print_side = printSide
        raw.width = width
        raw.height = height
        raw.ribbon_type = ribbonType
        raw.print_mode = printMode
        raw.half_offset = halfOffset
        return raw
    }
}

// MARK: - Thermal Options & Output

public struct ThermalConfig: Equatable {
    public var enabled: Bool
    public var mode: ThermalMode
    public var weight: Double
    public var keepRatio: Double
    public var up3: Double
    public var up2: Double
    public var up2s: Double
    public var up1: Double
    public var up1s: Double
    public var cur: Double
    public var dn: Double

    internal init(raw: colorocket_thermal) {
        self.enabled = raw.enabled != 0
        self.mode = ThermalMode(rawValue: raw.mode) ?? .additive
        self.weight = raw.weight
        self.keepRatio = raw.keep_ratio
        self.up3 = raw.up3
        self.up2 = raw.up2
        self.up2s = raw.up2s
        self.up1 = raw.up1
        self.up1s = raw.up1s
        self.cur = raw.cur
        self.dn = raw.dn
    }

    internal func toRaw() -> colorocket_thermal {
        var t = colorocket_thermal()
        t.enabled = enabled ? 1 : 0
        t.mode = mode.rawValue
        t.weight = weight
        t.keep_ratio = keepRatio
        t.up3 = up3
        t.up2 = up2
        t.up2s = up2s
        t.up1 = up1
        t.up1s = up1s
        t.cur = cur
        t.dn = dn
        return t
    }
}

public struct ThermalOptions {
    public var frameWidth: Int32
    public var frameHeight: Int32
    public var fitEnabled: Bool
    public var fitBasis: FitBasis
    public var rotateLandscape: Bool
    public var paperRGB: (UInt8, UInt8, UInt8)

    public var sharpenEnabled: Bool
    public var sharpenRadius: Int32
    public var sharpenThreshold: Int32
    public var sharpenAmount: Double
    public var sharpenSigma: Double

    public var srcProfile: String?
    public var dstProfile: String?
    public var intent: IccIntent
    public var blackPointCompensation: Bool
    public var noPrecalc: Bool
    public var blackMode: BlackMode
    public var blackWeight: (Double, Double, Double)

    public var lutEnabled: Bool
    public var channelOrder: (Int32, Int32, Int32)
    public var lutFile: String?

    public var thermal: (ThermalConfig, ThermalConfig, ThermalConfig)

    public init() {
        var raw = colorocket_thermal_options()
        colorocket_thermal_options_init(&raw)
        self.frameWidth = raw.frame_width
        self.frameHeight = raw.frame_height
        self.fitEnabled = raw.fit_enabled != 0
        self.fitBasis = FitBasis(rawValue: raw.fit_basis) ?? .height
        self.rotateLandscape = raw.rotate_landscape != 0
        self.paperRGB = raw.paper_rgb

        self.sharpenEnabled = raw.sharpen_enabled != 0
        self.sharpenRadius = raw.sharpen_radius
        self.sharpenThreshold = raw.sharpen_threshold
        self.sharpenAmount = raw.sharpen_amount
        self.sharpenSigma = raw.sharpen_sigma

        self.srcProfile = raw.src_profile.map { String(cString: $0) }
        self.dstProfile = raw.dst_profile.map { String(cString: $0) }
        self.intent = IccIntent(rawValue: raw.intent) ?? .relativeColorimetric
        self.blackPointCompensation = raw.black_point_compensation != 0
        self.noPrecalc = raw.no_precalc != 0
        self.blackMode = BlackMode(rawValue: raw.black_mode) ?? .fold
        self.blackWeight = raw.black_weight

        self.lutEnabled = raw.lut_enabled != 0
        self.channelOrder = raw.channel_order
        self.lutFile = raw.lut_file.map { String(cString: $0) }

        self.thermal = (
            ThermalConfig(raw: raw.thermal.0),
            ThermalConfig(raw: raw.thermal.1),
            ThermalConfig(raw: raw.thermal.2)
        )
    }

    internal func withRawOptions<R>(_ body: (UnsafePointer<colorocket_thermal_options>) throws -> R) rethrows -> R {
        var raw = colorocket_thermal_options()
        colorocket_thermal_options_init_ex(&raw, MemoryLayout<colorocket_thermal_options>.size)
        raw.frame_width = frameWidth
        raw.frame_height = frameHeight
        raw.fit_enabled = fitEnabled ? 1 : 0
        raw.fit_basis = fitBasis.rawValue
        raw.rotate_landscape = rotateLandscape ? 1 : 0
        raw.paper_rgb = paperRGB

        raw.sharpen_enabled = sharpenEnabled ? 1 : 0
        raw.sharpen_radius = sharpenRadius
        raw.sharpen_threshold = sharpenThreshold
        raw.sharpen_amount = sharpenAmount
        raw.sharpen_sigma = sharpenSigma

        raw.intent = intent.rawValue
        raw.black_point_compensation = blackPointCompensation ? 1 : 0
        raw.no_precalc = noPrecalc ? 1 : 0
        raw.black_mode = blackMode.rawValue
        raw.black_weight = blackWeight

        raw.lut_enabled = lutEnabled ? 1 : 0
        raw.channel_order = channelOrder
        raw.thermal = (thermal.0.toRaw(), thermal.1.toRaw(), thermal.2.toRaw())

        func withOptionalCString<T>(_ s: String?, _ f: (UnsafePointer<CChar>?) throws -> T) rethrows -> T {
            if let s = s {
                return try s.withCString { try f($0) }
            }
            return try f(nil)
        }

        return try withOptionalCString(srcProfile) { srcPtr in
            try withOptionalCString(dstProfile) { dstPtr in
                try withOptionalCString(lutFile) { lutPtr in
                    raw.src_profile = srcPtr
                    raw.dst_profile = dstPtr
                    raw.lut_file = lutPtr
                    return try withUnsafePointer(to: &raw) { try body($0) }
                }
            }
        }
    }
}

public typealias ColorocketOptions = ThermalOptions

public struct ThermalOutput: Equatable {
    public let planes: Data
    public let width: Int
    public let height: Int
    public let notes: String

    public var planeSize: Int { width * height }
}

public typealias ColorocketOutput = ThermalOutput

// MARK: - Internal Helpers

private func cCharTupleToString<T>(_ tuple: T) -> String {
    withUnsafeBytes(of: tuple) { rawBuf in
        let bytes = rawBuf.bindMemory(to: UInt8.self)
        let len = bytes.firstIndex(of: 0) ?? bytes.count
        return String(decoding: bytes.prefix(len), as: UTF8.self)
    }
}

private func copyAndFreeBuffer(_ buf: inout colorocket_buffer) -> Data {
    defer { colorocket_buffer_free(&buf) }
    guard let ptr = buf.data, buf.len > 0 else {
        return Data()
    }
    return Data(bytes: ptr, count: buf.len)
}

private func checkRc(_ rc: Int32) throws {
    if rc != COLOROCKET_OK {
        throw ColorocketError.fromCode(rc)
    }
}

private func withOptionalUInt8Bytes<R>(_ data: Data?, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    if let data = data, !data.isEmpty {
        return try data.withUnsafeBytes { rawBuf in
            try body(rawBuf.bindMemory(to: UInt8.self).baseAddress, rawBuf.count)
        }
    }
    return try body(nil, 0)
}

private func withOptionalRawBytes<R>(_ data: Data?, _ body: (UnsafeRawPointer?, Int) throws -> R) rethrows -> R {
    if let data = data, !data.isEmpty {
        return try data.withUnsafeBytes { rawBuf in
            try body(rawBuf.baseAddress, rawBuf.count)
        }
    }
    return try body(nil, 0)
}

// MARK: - Unified Root Handle & 6 Isolated Namespaces

public final class Colorocket {
    public static let defaultRegistry = "https://github.com/prtmax/colorocket/releases/download"
    public static let defaultVersion = "2.0.2"
    public static let defaultVariant = "moxcms"

    public static let shared = Colorocket()

    public let color = ColorNamespace()
    public let image = ImageNamespace()
    public let halftone = HalftoneNamespace()
    public let codec = CodecNamespace()
    public let sublimation = SublimationNamespace()
    public let thermal = ThermalNamespace()

    public init() {}

    public static func resolveRegistry(_ override: String? = nil) -> String {
        let env = ProcessInfo.processInfo.environment["COLOROCKET_REGISTRY"]
        let base = (override?.isEmpty == false ? override : nil)
            ?? (env?.isEmpty == false ? env : nil)
            ?? defaultRegistry
        return base.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    public static func artifactUrl(
        version: String = defaultVersion,
        variant: String = defaultVariant,
        registry: String? = nil
    ) -> String {
        let ver = version.hasPrefix("v") ? String(version.dropFirst()) : version
        return "\(resolveRegistry(registry))/v\(ver)/Colorocket-v\(ver)-\(variant).xcframework.zip"
    }

    public static func version() -> String {
        guard let ptr = colorocket_version() else { return "" }
        return String(cString: ptr)
    }

    public static func lastError() -> String {
        guard let ptr = colorocket_last_error() else { return "" }
        return String(cString: ptr)
    }

    public static func lastErrorCode() -> Int32 {
        colorocket_last_error_code()
    }

    public static func moduleDir() throws -> String {
        var buf = [CChar](repeating: 0, count: 4096)
        let rc = buf.withUnsafeMutableBufferPointer { ptr in
            colorocket_module_dir(ptr.baseAddress, Int32(ptr.count))
        }
        try checkRc(rc)
        return String(cString: buf)
    }

    public func version() -> String { Self.version() }
    public func lastError() -> String { Self.lastError() }
    public func lastErrorCode() -> Int32 { Self.lastErrorCode() }
    public func moduleDir() throws -> String { try Self.moduleDir() }
}

// MARK: - 1. Color Namespace (`colorocket_icc_*`)

public struct ColorNamespace {
    public init() {}

    public func probeProfile(
        iccData: Data,
        backend: IccBackend = .default
    ) throws -> ProfileInfo {
        var raw = colorocket_profile_info()
        let rc = iccData.withUnsafeBytes { buf in
            colorocket_icc_probe(
                buf.bindMemory(to: UInt8.self).baseAddress,
                buf.count,
                backend.rawValue,
                &raw
            )
        }
        try checkRc(rc)
        return ProfileInfo(raw: raw)
    }

    public func iccTransformRgba(
        srcIcc: Data? = nil,
        dstIcc: Data,
        rgbaIn: Data,
        width: UInt32,
        height: UInt32,
        intent: IccIntent = .perceptual,
        bpc: Bool = true,
        backend: IccBackend = .default
    ) throws -> Data {
        var out = Data(count: Int(width) * Int(height) * 4)
        let rc: Int32 = withOptionalUInt8Bytes(srcIcc) { srcPtr, srcLen in
            dstIcc.withUnsafeBytes { dstBuf in
                rgbaIn.withUnsafeBytes { inBuf in
                    out.withUnsafeMutableBytes { outBuf in
                        colorocket_icc_transform_rgba(
                            srcPtr,
                            srcLen,
                            dstBuf.bindMemory(to: UInt8.self).baseAddress,
                            dstBuf.count,
                            inBuf.bindMemory(to: UInt8.self).baseAddress,
                            width,
                            height,
                            intent.rawValue,
                            bpc ? 1 : 0,
                            backend.rawValue,
                            outBuf.bindMemory(to: UInt8.self).baseAddress,
                            outBuf.count
                        )
                    }
                }
            }
        }
        try checkRc(rc)
        return out
    }

    public func cmyToSrgbPreview(
        dstIcc: Data? = nil,
        c: Data,
        m: Data,
        y: Data,
        width: UInt32,
        height: UInt32,
        backend: IccBackend = .default
    ) throws -> PreviewImage {
        var rgbOut = Data(count: Int(width) * Int(height) * 3)
        var methodBuf = [CChar](repeating: 0, count: 64)
        let rc: Int32 = withOptionalUInt8Bytes(dstIcc) { iccPtr, iccLen in
            c.withUnsafeBytes { cBuf in
                m.withUnsafeBytes { mBuf in
                    y.withUnsafeBytes { yBuf in
                        rgbOut.withUnsafeMutableBytes { outBuf in
                            methodBuf.withUnsafeMutableBufferPointer { mPtr in
                                colorocket_icc_cmy_to_srgb_preview(
                                    iccPtr,
                                    iccLen,
                                    cBuf.bindMemory(to: UInt8.self).baseAddress,
                                    mBuf.bindMemory(to: UInt8.self).baseAddress,
                                    yBuf.bindMemory(to: UInt8.self).baseAddress,
                                    width,
                                    height,
                                    backend.rawValue,
                                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                                    outBuf.count,
                                    mPtr.baseAddress,
                                    mPtr.count
                                )
                            }
                        }
                    }
                }
            }
        }
        try checkRc(rc)
        return PreviewImage(
            rgb: rgbOut,
            width: Int(width),
            height: Int(height),
            method: String(cString: methodBuf)
        )
    }
}

// MARK: - 2. Image Namespace (`colorocket_img_*`)

public struct ImageNamespace {
    public init() {}

    public func rgbaToRgbWhite(rgbaIn: Data, pixelCount: Int) throws -> Data {
        var out = Data(count: pixelCount * 3)
        let rc = rgbaIn.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_img_rgba_to_rgb_white(
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    pixelCount,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }

    public func rgbToCmykPlanes(rgbIn: Data, width: UInt32, height: UInt32) throws -> CmykPlanes {
        let planeSize = Int(width) * Int(height)
        var c = Data(count: planeSize)
        var m = Data(count: planeSize)
        var y = Data(count: planeSize)
        var k = Data(count: planeSize)
        let rc = rgbIn.withUnsafeBytes { inBuf in
            c.withUnsafeMutableBytes { cBuf in
                m.withUnsafeMutableBytes { mBuf in
                    y.withUnsafeMutableBytes { yBuf in
                        k.withUnsafeMutableBytes { kBuf in
                            colorocket_img_rgb_to_cmyk_planes(
                                inBuf.bindMemory(to: UInt8.self).baseAddress,
                                width,
                                height,
                                cBuf.bindMemory(to: UInt8.self).baseAddress,
                                mBuf.bindMemory(to: UInt8.self).baseAddress,
                                yBuf.bindMemory(to: UInt8.self).baseAddress,
                                kBuf.bindMemory(to: UInt8.self).baseAddress,
                                planeSize
                            )
                        }
                    }
                }
            }
        }
        try checkRc(rc)
        return CmykPlanes(c: c, m: m, y: y, k: k, width: Int(width), height: Int(height))
    }

    public func rgbToCmyPlanes(rgbIn: Data, width: UInt32, height: UInt32) throws -> CmyPlanes {
        let planeSize = Int(width) * Int(height)
        var c = Data(count: planeSize)
        var m = Data(count: planeSize)
        var y = Data(count: planeSize)
        let rc = rgbIn.withUnsafeBytes { inBuf in
            c.withUnsafeMutableBytes { cBuf in
                m.withUnsafeMutableBytes { mBuf in
                    y.withUnsafeMutableBytes { yBuf in
                        colorocket_img_rgb_to_cmy_planes(
                            inBuf.bindMemory(to: UInt8.self).baseAddress,
                            width,
                            height,
                            cBuf.bindMemory(to: UInt8.self).baseAddress,
                            mBuf.bindMemory(to: UInt8.self).baseAddress,
                            yBuf.bindMemory(to: UInt8.self).baseAddress,
                            planeSize
                        )
                    }
                }
            }
        }
        try checkRc(rc)
        return CmyPlanes(c: c, m: m, y: y, width: Int(width), height: Int(height))
    }

    public func rgbToMonoDarkness(rgbIn: Data, width: UInt32, height: UInt32) throws -> Data {
        var out = Data(count: Int(width) * Int(height))
        let rc = rgbIn.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_img_rgb_to_mono_darkness(
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }

    public func verticalLineBeautify(rgbaIn: Data, width: UInt32, height: UInt32) throws -> Data {
        var out = Data(count: Int(width) * Int(height) * 4)
        let rc = rgbaIn.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_img_vertical_line_beautify(
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }

    public func computeCanvasGeometry(_ request: CanvasGeometryRequest) throws -> CanvasGeometry {
        var rawReq = request.toRaw()
        var rawOut = colorocket_canvas_geometry()
        let rc = colorocket_img_canvas_geometry(&rawReq, &rawOut)
        try checkRc(rc)
        return CanvasGeometry(raw: rawOut)
    }

    public func exifOrientation(data: Data) throws -> Int32 {
        var orientation: Int32 = 1
        let rc = data.withUnsafeBytes { rawBuf in
            colorocket_img_exif_orientation(rawBuf.baseAddress, rawBuf.count, &orientation)
        }
        try checkRc(rc)
        return orientation
    }

    public func applyOrientation(
        rgb: Data,
        width: Int32,
        height: Int32,
        orientation: Int32
    ) throws -> (data: Data, width: Int, height: Int) {
        var out = Data(count: Int(width) * Int(height) * 3)
        var outW: Int32 = 0
        var outH: Int32 = 0
        let rc = rgb.withUnsafeBytes { srcBuf in
            out.withUnsafeMutableBytes { dstBuf in
                colorocket_img_apply_orientation(
                    srcBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    orientation,
                    dstBuf.bindMemory(to: UInt8.self).baseAddress,
                    dstBuf.count,
                    &outW,
                    &outH
                )
            }
        }
        try checkRc(rc)
        return (out, Int(outW), Int(outH))
    }
}

// MARK: - 3. Halftone Namespace (`colorocket_halftone_*`)

public struct HalftoneNamespace {
    public init() {}

    public func dither(
        algo: DitherAlgorithm,
        bufIn: Data,
        width: UInt32,
        height: UInt32,
        channels: UInt8,
        threshold: UInt8 = 128
    ) throws -> Data {
        var out = Data(count: Int(width) * Int(height) * Int(channels))
        let rc = bufIn.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_halftone_dither(
                    algo.rawValue,
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    channels,
                    threshold,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }

    public func ditherStrip(
        algo: DitherAlgorithm,
        bufIn: Data,
        width: UInt32,
        rows: UInt32,
        hasNextRow: Bool,
        channels: UInt8,
        threshold: UInt8 = 128,
        rowOffset: UInt32 = 0,
        carryErrRow: inout [Int32]
    ) throws -> Data {
        let totalRows = Int(rows) + (hasNextRow ? 1 : 0)
        var out = Data(count: totalRows * Int(width) * Int(channels))
        let rc: Int32 = bufIn.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                if carryErrRow.isEmpty {
                    return colorocket_halftone_dither_strip(
                        algo.rawValue,
                        inBuf.bindMemory(to: UInt8.self).baseAddress,
                        width,
                        rows,
                        hasNextRow ? 1 : 0,
                        channels,
                        threshold,
                        rowOffset,
                        nil,
                        0,
                        outBuf.bindMemory(to: UInt8.self).baseAddress,
                        outBuf.count
                    )
                }
                return carryErrRow.withUnsafeMutableBufferPointer { carryBuf in
                    colorocket_halftone_dither_strip(
                        algo.rawValue,
                        inBuf.bindMemory(to: UInt8.self).baseAddress,
                        width,
                        rows,
                        hasNextRow ? 1 : 0,
                        channels,
                        threshold,
                        rowOffset,
                        carryBuf.baseAddress,
                        carryBuf.count,
                        outBuf.bindMemory(to: UInt8.self).baseAddress,
                        outBuf.count
                    )
                }
            }
        }
        try checkRc(rc)
        return out
    }

    public func ditherStrip(
        algo: DitherAlgorithm,
        bufIn: Data,
        width: UInt32,
        rows: UInt32,
        hasNextRow: Bool,
        channels: UInt8,
        threshold: UInt8 = 128,
        rowOffset: UInt32 = 0
    ) throws -> Data {
        var empty: [Int32] = []
        return try ditherStrip(
            algo: algo,
            bufIn: bufIn,
            width: width,
            rows: rows,
            hasNextRow: hasNextRow,
            channels: channels,
            threshold: threshold,
            rowOffset: rowOffset,
            carryErrRow: &empty
        )
    }

    public func packBitsMsb(
        channelIn: Data,
        width: UInt32,
        rows: UInt32,
        threshold: UInt8 = 128
    ) throws -> PackedBitPlane {
        var raw = colorocket_packed_bit_plane()
        let rc = channelIn.withUnsafeBytes { inBuf in
            colorocket_halftone_pack_bits_msb(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                width,
                rows,
                threshold,
                &raw
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&raw.packed_bits)
            throw ColorocketError.fromCode(rc)
        }
        let packed = copyAndFreeBuffer(&raw.packed_bits)
        return PackedBitPlane(
            packedBits: packed,
            alignedWidth: raw.aligned_width,
            stride: raw.stride,
            rows: raw.rows,
            dotCount: raw.dot_count
        )
    }

    public func unpackBitsMsb(plane: PackedBitPlane, width: UInt32) throws -> Data {
        var out = Data(count: Int(width) * Int(plane.rows))
        let rc = plane.packedBits.withUnsafeBytes { bitsBuf in
            out.withUnsafeMutableBytes { outBuf in
                var raw = colorocket_packed_bit_plane()
                raw.packed_bits = colorocket_buffer(
                    data: UnsafeMutablePointer(mutating: bitsBuf.bindMemory(to: UInt8.self).baseAddress),
                    len: bitsBuf.count
                )
                raw.aligned_width = plane.alignedWidth
                raw.stride = plane.stride
                raw.rows = plane.rows
                raw.dot_count = plane.dotCount
                return colorocket_halftone_unpack_bits_msb(
                    &raw,
                    width,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }
}

// MARK: - 4. Codec Namespace (`colorocket_codec_*`)

public struct CodecNamespace {
    public init() {}

    public func t82EncodeBand(
        packedBits: Data,
        alignedWidth: UInt32,
        rows: UInt32,
        options: T82Options = .default
    ) throws -> Data {
        var outBuf = colorocket_buffer()
        let rc = packedBits.withUnsafeBytes { inBuf in
            colorocket_codec_t82_encode_band(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                inBuf.count,
                alignedWidth,
                rows,
                options.rawValue,
                &outBuf
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }

    public func t82DecodeBand(
        jbigPayload: Data,
        alignedWidth: UInt32,
        rows: UInt32,
        options: T82Options = .default
    ) throws -> Data {
        let outSize = (Int(alignedWidth) / 8) * Int(rows)
        var out = Data(count: outSize)
        let rc = jbigPayload.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_codec_t82_decode_band(
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    inBuf.count,
                    alignedWidth,
                    rows,
                    options.rawValue,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }

    public func lzo1xCompress(input: Data) throws -> Data {
        var outBuf = colorocket_buffer()
        let rc = input.withUnsafeBytes { inBuf in
            colorocket_codec_lzo1x_compress(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                inBuf.count,
                &outBuf
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }

    public func lzo1xDecompress(input: Data, expectedLen: Int) throws -> Data {
        var out = Data(count: expectedLen)
        let rc = input.withUnsafeBytes { inBuf in
            out.withUnsafeMutableBytes { outBuf in
                colorocket_codec_lzo1x_decompress(
                    inBuf.bindMemory(to: UInt8.self).baseAddress,
                    inBuf.count,
                    expectedLen,
                    outBuf.bindMemory(to: UInt8.self).baseAddress,
                    outBuf.count
                )
            }
        }
        try checkRc(rc)
        return out
    }
}

// MARK: - 5. Sublimation Namespace (`colorocket_sublim_*`)

public struct SublimationNamespace {
    public init() {}

    public func encodeYmc(rgba: Data, width: UInt32, height: UInt32) throws -> YmcPlanes {
        let planeSize = Int(width) * Int(height)
        var y = Data(count: planeSize)
        var m = Data(count: planeSize)
        var c = Data(count: planeSize)
        let rc = rgba.withUnsafeBytes { inBuf in
            y.withUnsafeMutableBytes { yBuf in
                m.withUnsafeMutableBytes { mBuf in
                    c.withUnsafeMutableBytes { cBuf in
                        colorocket_sublim_encode_ymc(
                            inBuf.bindMemory(to: UInt8.self).baseAddress,
                            width,
                            height,
                            yBuf.bindMemory(to: UInt8.self).baseAddress,
                            mBuf.bindMemory(to: UInt8.self).baseAddress,
                            cBuf.bindMemory(to: UInt8.self).baseAddress,
                            planeSize
                        )
                    }
                }
            }
        }
        try checkRc(rc)
        return YmcPlanes(y: y, m: m, c: c, width: Int(width), height: Int(height))
    }

    public func encodeKPlane(gray: Data, width: UInt32, height: UInt32) throws -> Data {
        var outBuf = colorocket_buffer()
        let rc = gray.withUnsafeBytes { inBuf in
            colorocket_sublim_encode_k_plane(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                width,
                height,
                &outBuf
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }

    public func encodeOPlane(spec: RibbonPlaneSpec) throws -> Data {
        var rawSpec = spec.toRaw()
        var outBuf = colorocket_buffer()
        let rc = colorocket_sublim_encode_o_plane(&rawSpec, &outBuf)
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }

    public func encodeSPlane(gray: Data, spec: RibbonPlaneSpec) throws -> Data {
        var rawSpec = spec.toRaw()
        var outBuf = colorocket_buffer()
        let rc = gray.withUnsafeBytes { inBuf in
            colorocket_sublim_encode_s_plane(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                inBuf.count,
                &rawSpec,
                &outBuf
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }

    public func encodeWPlane(gray: Data, spec: RibbonPlaneSpec) throws -> Data {
        var rawSpec = spec.toRaw()
        var outBuf = colorocket_buffer()
        let rc = gray.withUnsafeBytes { inBuf in
            colorocket_sublim_encode_w_plane(
                inBuf.bindMemory(to: UInt8.self).baseAddress,
                inBuf.count,
                &rawSpec,
                &outBuf
            )
        }
        if rc != COLOROCKET_OK {
            colorocket_buffer_free(&outBuf)
            throw ColorocketError.fromCode(rc)
        }
        return copyAndFreeBuffer(&outBuf)
    }
}

// MARK: - 6. Thermal Namespace (`colorocket_thermal_*`)

public struct ThermalNamespace {
    public init() {}

    public func createEngine(
        options: ThermalOptions = ThermalOptions(),
        srcIcc: Data? = nil,
        dstIcc: Data? = nil,
        backend: IccBackend = .default
    ) throws -> ColorocketThermalEngine {
        try ColorocketThermalEngine(options: options, srcIcc: srcIcc, dstIcc: dstIcc, backend: backend)
    }

    public func convert(
        options: ThermalOptions = ThermalOptions(),
        rgb: Data,
        width: Int32,
        height: Int32
    ) throws -> ThermalOutput {
        let outWGuess = options.fitEnabled ? Int(options.frameWidth) : Int(width)
        let outHGuess = options.fitEnabled ? Int(options.frameHeight) : Int(height)
        var out = Data(count: max(outWGuess * outHGuess, Int(width) * Int(height)) * 3)
        var actualW: Int32 = 0
        var actualH: Int32 = 0
        let rc: Int32 = options.withRawOptions { optPtr in
            rgb.withUnsafeBytes { inBuf in
                out.withUnsafeMutableBytes { outBuf in
                    colorocket_thermal_convert(
                        optPtr,
                        inBuf.bindMemory(to: UInt8.self).baseAddress,
                        width,
                        height,
                        outBuf.bindMemory(to: UInt8.self).baseAddress,
                        outBuf.count,
                        &actualW,
                        &actualH
                    )
                }
            }
        }
        try checkRc(rc)
        let exactBytes = Int(actualW) * Int(actualH) * 3
        if out.count > exactBytes {
            out = out.prefix(exactBytes)
        }
        return ThermalOutput(planes: out, width: Int(actualW), height: Int(actualH), notes: "")
    }
}

public final class ColorocketThermalEngine {
    private var handle: OpaquePointer?

    public init(
        options: ThermalOptions = ThermalOptions(),
        srcIcc: Data? = nil,
        dstIcc: Data? = nil,
        backend: IccBackend = .default
    ) throws {
        var ptr: OpaquePointer?
        let rc: Int32 = options.withRawOptions { optPtr in
            if backend == .default && (srcIcc == nil || srcIcc!.isEmpty) && (dstIcc == nil || dstIcc!.isEmpty) {
                ptr = colorocket_thermal_create(optPtr)
                return ptr != nil ? COLOROCKET_OK : colorocket_last_error_code()
            }
            return withOptionalRawBytes(srcIcc) { srcPtr, srcLen in
                withOptionalRawBytes(dstIcc) { dstPtr, dstLen in
                    if backend == .default {
                        return colorocket_thermal_create_ex(optPtr, srcPtr, srcLen, dstPtr, dstLen, &ptr)
                    }
                    return colorocket_thermal_create_with_backend(
                        optPtr,
                        srcPtr,
                        srcLen,
                        dstPtr,
                        dstLen,
                        backend.rawValue,
                        &ptr
                    )
                }
            }
        }
        if rc != COLOROCKET_OK || ptr == nil {
            throw ColorocketError.fromCode(rc == COLOROCKET_OK ? COLOROCKET_E_RUN : rc)
        }
        self.handle = ptr
    }

    public func close() {
        if let h = handle {
            colorocket_thermal_destroy(h)
            handle = nil
        }
    }

    deinit {
        close()
    }

    public var describe: String {
        guard let h = handle, let ptr = colorocket_thermal_describe(h) else { return "" }
        return String(cString: ptr)
    }

    public var notes: String {
        guard let h = handle, let ptr = colorocket_thermal_notes(h) else { return "" }
        return String(cString: ptr)
    }

    public func outSize(inputWidth: Int32, inputHeight: Int32) throws -> (width: Int, height: Int) {
        guard let h = handle else { throw ColorocketError.runtime("engine destroyed") }
        var outW: Int32 = 0
        var outH: Int32 = 0
        let rc = colorocket_thermal_out_size(h, inputWidth, inputHeight, &outW, &outH)
        try checkRc(rc)
        return (Int(outW), Int(outH))
    }

    public func run(
        rgb: Data,
        width: Int32,
        height: Int32
    ) throws -> ThermalOutput {
        guard let h = handle else { throw ColorocketError.runtime("engine destroyed") }
        let (outW, outH) = try outSize(inputWidth: width, inputHeight: height)
        var out = Data(count: outW * outH * 3)
        var actualW: Int32 = 0
        var actualH: Int32 = 0
        let rc = rgb.withUnsafeBytes { srcBuf in
            out.withUnsafeMutableBytes { dstBuf in
                colorocket_thermal_run(
                    h,
                    srcBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    dstBuf.bindMemory(to: UInt8.self).baseAddress,
                    dstBuf.count,
                    &actualW,
                    &actualH
                )
            }
        }
        try checkRc(rc)
        return ThermalOutput(planes: out, width: Int(actualW), height: Int(actualH), notes: notes)
    }

    public func runEx(
        pixels: Data,
        width: Int32,
        height: Int32,
        stride: Int = 0,
        format: PixelFormat = .rgb8
    ) throws -> ThermalOutput {
        guard let h = handle else { throw ColorocketError.runtime("engine destroyed") }
        let (outW, outH) = try outSize(inputWidth: width, inputHeight: height)
        var out = Data(count: outW * outH * 3)
        var actualW: Int32 = 0
        var actualH: Int32 = 0
        let rc = pixels.withUnsafeBytes { srcBuf in
            out.withUnsafeMutableBytes { dstBuf in
                colorocket_thermal_run_ex(
                    h,
                    srcBuf.bindMemory(to: UInt8.self).baseAddress,
                    width,
                    height,
                    stride,
                    format.rawValue,
                    dstBuf.bindMemory(to: UInt8.self).baseAddress,
                    dstBuf.count,
                    &actualW,
                    &actualH
                )
            }
        }
        try checkRc(rc)
        return ThermalOutput(planes: out, width: Int(actualW), height: Int(actualH), notes: notes)
    }

    public func preview(_ output: ThermalOutput) throws -> PreviewImage {
        try preview(planes: output.planes, width: Int32(output.width), height: Int32(output.height))
    }

    public func preview(planes: Data, width: Int32, height: Int32) throws -> PreviewImage {
        guard let h = handle else { throw ColorocketError.runtime("engine destroyed") }
        var rgbOut = Data(count: Int(width) * Int(height) * 3)
        var methodBuf = [CChar](repeating: 0, count: 64)
        let rc = planes.withUnsafeBytes { srcBuf in
            rgbOut.withUnsafeMutableBytes { dstBuf in
                methodBuf.withUnsafeMutableBufferPointer { mPtr in
                    colorocket_thermal_preview(
                        h,
                        srcBuf.bindMemory(to: UInt8.self).baseAddress,
                        width,
                        height,
                        dstBuf.bindMemory(to: UInt8.self).baseAddress,
                        dstBuf.count,
                        mPtr.baseAddress,
                        mPtr.count
                    )
                }
            }
        }
        try checkRc(rc)
        return PreviewImage(
            rgb: rgbOut,
            width: Int(width),
            height: Int(height),
            method: String(cString: methodBuf)
        )
    }
}

public typealias ColorocketEngine = ColorocketThermalEngine
