package com.prtmax.colorocket

import com.sun.jna.IntegerType
import com.sun.jna.Library
import com.sun.jna.Memory
import com.sun.jna.Native
import com.sun.jna.Pointer
import com.sun.jna.Structure
import com.sun.jna.ptr.IntByReference
import com.sun.jna.ptr.PointerByReference
import java.io.Closeable
import java.nio.charset.StandardCharsets

// MARK: - Enums & Error

enum class ColorocketErrorCode(val value: Int) {
    OK(0),
    ARG(1),
    BUFFER(2),
    CONFIG(3),
    RUN(4),
    IO(5),
    CODEC(6),
}

enum class PixelFormat(val value: Int) {
    RGB8(0),
    RGBA8(1),
    BGRA8(2),
    RGBX8(3),
}

enum class IccBackend(val value: Int) {
    DEFAULT(0),
    MOXCMS(1),
    LCMS2(2),
}

enum class IccIntent(val value: Int) {
    PERCEPTUAL(0),
    RELATIVE_COLORIMETRIC(1),
    SATURATION(2),
    ABSOLUTE_COLORIMETRIC(3),
}

enum class BlackMode(val value: Int) {
    FOLD(0),
    DROP(1),
}

enum class FitBasis(val value: Int) {
    HEIGHT(0),
    WIDTH(1),
}

enum class ThermalMode(val value: Int) {
    ADDITIVE(0),
    RELATIVE(1),
}

enum class DitherAlgorithm(val value: Int) {
    THRESHOLD(0),
    FLOYD_STEINBERG(1),
    VENDOR_RGB_LUT(2),
    VENDOR_MONO_SERPENTINE(3),
    BAYER8X8_INKJET(4),
    BAYER8X8_SUBLIMATION(5),
    TEXT_LINE_ENHANCE(6),
}

object T82Options {
    const val TPBON: Int = 8
    const val LRLTWO: Int = 64
    const val DEFAULT: Int = 72
}

class ColorocketException(val code: Int, message: String) : RuntimeException("[colorocket error $code] $message")

class SizeT @JvmOverloads constructor(value: Long = 0L) : IntegerType(Native.SIZE_T_SIZE, value, true) {
    override fun toByte(): Byte = toLong().toByte()
    override fun toShort(): Short = toLong().toShort()
}

// MARK: - Native JNA Structures (matching colorocket.h v2.0.2)

@Structure.FieldOrder("data", "len")
open class NativeBuffer : Structure() {
    @JvmField var data: Pointer? = null
    @JvmField var len: SizeT = SizeT(0L)

    class ByValue : NativeBuffer(), Structure.ByValue
}

@Structure.FieldOrder("packed_bits", "aligned_width", "stride", "rows", "dot_count")
open class NativePackedBitPlane : Structure() {
    @JvmField var packed_bits: NativeBuffer.ByValue = NativeBuffer.ByValue()
    @JvmField var aligned_width: Int = 0
    @JvmField var stride: Int = 0
    @JvmField var rows: Int = 0
    @JvmField var dot_count: Int = 0
}

@Structure.FieldOrder("colorspace", "device_class", "pcs", "description", "channels")
open class NativeProfileInfo : Structure() {
    @JvmField var colorspace: ByteArray = ByteArray(16)
    @JvmField var device_class: ByteArray = ByteArray(16)
    @JvmField var pcs: ByteArray = ByteArray(16)
    @JvmField var description: ByteArray = ByteArray(256)
    @JvmField var channels: Int = 0
}

@Structure.FieldOrder(
    "paper_width_mm", "paper_height_mm", "dpi_x", "dpi_y",
    "borderless", "nup", "src_width", "src_height", "round_page_dims"
)
open class NativeCanvasGeometryRequest : Structure() {
    @JvmField var paper_width_mm: Double = 0.0
    @JvmField var paper_height_mm: Double = 0.0
    @JvmField var dpi_x: Int = 0
    @JvmField var dpi_y: Int = 0
    @JvmField var borderless: Int = 0
    @JvmField var nup: Int = 1
    @JvmField var src_width: Int = 0
    @JvmField var src_height: Int = 0
    @JvmField var round_page_dims: Int = 0
}

@Structure.FieldOrder("x", "y", "width", "height")
open class NativeCanvasRect : Structure() {
    @JvmField var x: Int = 0
    @JvmField var y: Int = 0
    @JvmField var width: Int = 0
    @JvmField var height: Int = 0

    class ByValue : NativeCanvasRect(), Structure.ByValue
}

@Structure.FieldOrder(
    "page_width_px", "page_height_px", "aligned_width_px", "canvas_width_px", "canvas_height_px",
    "nup_cols", "nup_rows", "nup_slots", "printable_rect", "slot_count", "slot_rects", "rotate_source"
)
open class NativeCanvasGeometry : Structure() {
    @JvmField var page_width_px: Int = 0
    @JvmField var page_height_px: Int = 0
    @JvmField var aligned_width_px: Int = 0
    @JvmField var canvas_width_px: Int = 0
    @JvmField var canvas_height_px: Int = 0
    @JvmField var nup_cols: Int = 0
    @JvmField var nup_rows: Int = 0
    @JvmField var nup_slots: Int = 0
    @JvmField var printable_rect: NativeCanvasRect.ByValue = NativeCanvasRect.ByValue()
    @JvmField var slot_count: Int = 0
    @JvmField var slot_rects: Array<NativeCanvasRect.ByValue> = Array(64) { NativeCanvasRect.ByValue() }
    @JvmField var rotate_source: Int = 0
}

@Structure.FieldOrder("print_side", "width", "height", "ribbon_type", "print_mode", "half_offset")
open class NativeRibbonPlaneSpec : Structure() {
    @JvmField var print_side: Int = 0
    @JvmField var width: Int = 0
    @JvmField var height: Int = 0
    @JvmField var ribbon_type: Int = 0
    @JvmField var print_mode: Int = 0
    @JvmField var half_offset: Int = 0
}

@Structure.FieldOrder(
    "enabled", "mode", "weight", "keep_ratio",
    "up3", "up2", "up2s", "up1", "up1s", "cur", "dn"
)
open class NativeThermal : Structure() {
    @JvmField var enabled: Int = 0
    @JvmField var mode: Int = 0
    @JvmField var weight: Double = 0.0
    @JvmField var keep_ratio: Double = 0.0
    @JvmField var up3: Double = 0.0
    @JvmField var up2: Double = 0.0
    @JvmField var up2s: Double = 0.0
    @JvmField var up1: Double = 0.0
    @JvmField var up1s: Double = 0.0
    @JvmField var cur: Double = 0.0
    @JvmField var dn: Double = 0.0

    class ByValue : NativeThermal(), Structure.ByValue
}

@Structure.FieldOrder(
    "struct_size", "abi_version",
    "frame_width", "frame_height", "fit_enabled", "fit_basis", "rotate_landscape", "paper_rgb", "_reserved0",
    "sharpen_enabled", "sharpen_radius", "sharpen_threshold", "sharpen_amount", "sharpen_sigma",
    "src_profile", "dst_profile", "intent", "black_point_compensation", "no_precalc", "black_mode", "black_weight",
    "lut_enabled", "channel_order", "lut_file",
    "thermal"
)
open class NativeThermalOptions : Structure() {
    @JvmField var struct_size: Int = 0
    @JvmField var abi_version: Int = 0

    @JvmField var frame_width: Int = 640
    @JvmField var frame_height: Int = 1024
    @JvmField var fit_enabled: Int = 1
    @JvmField var fit_basis: Int = 0
    @JvmField var rotate_landscape: Int = 1
    @JvmField var paper_rgb: ByteArray = ByteArray(3)
    @JvmField var _reserved0: Byte = 0

    @JvmField var sharpen_enabled: Int = 1
    @JvmField var sharpen_radius: Int = 0
    @JvmField var sharpen_threshold: Int = 0
    @JvmField var sharpen_amount: Double = 0.0
    @JvmField var sharpen_sigma: Double = 0.0

    @JvmField var src_profile: String? = null
    @JvmField var dst_profile: String? = null
    @JvmField var intent: Int = 1
    @JvmField var black_point_compensation: Int = 1
    @JvmField var no_precalc: Int = 0
    @JvmField var black_mode: Int = 0
    @JvmField var black_weight: DoubleArray = DoubleArray(3)

    @JvmField var lut_enabled: Int = 1
    @JvmField var channel_order: IntArray = IntArray(3)
    @JvmField var lut_file: String? = null

    @JvmField var thermal: Array<NativeThermal.ByValue> = Array(3) { NativeThermal.ByValue() }
}

// MARK: - JNA Native Interface (All 42 C ABI Symbols)

interface ColorocketNative : Library {
    // Core / Memory (5)
    fun colorocket_version(): String
    fun colorocket_last_error(): String
    fun colorocket_last_error_code(): Int
    fun colorocket_module_dir(buf: ByteArray, bufSize: Int): Int
    fun colorocket_buffer_free(buf: NativeBuffer)

    // General ICC (3)
    fun colorocket_icc_probe(
        iccData: ByteArray,
        iccLen: SizeT,
        backend: Int,
        outInfo: NativeProfileInfo,
    ): Int

    fun colorocket_icc_transform_rgba(
        srcIcc: ByteArray?,
        srcIccLen: SizeT,
        dstIcc: ByteArray,
        dstIccLen: SizeT,
        rgbaIn: ByteArray,
        width: Int,
        height: Int,
        intent: Int,
        bpc: Int,
        backend: Int,
        rgbaOut: ByteArray,
        rgbaOutSize: SizeT,
    ): Int

    fun colorocket_icc_cmy_to_srgb_preview(
        dstIcc: ByteArray?,
        dstIccLen: SizeT,
        c: ByteArray,
        m: ByteArray,
        y: ByteArray,
        width: Int,
        height: Int,
        backend: Int,
        rgbOut: ByteArray,
        rgbOutSize: SizeT,
        methodBuf: ByteArray?,
        methodBufSize: SizeT,
    ): Int

    // General Image & Geometry (8)
    fun colorocket_img_rgba_to_rgb_white(
        rgbaIn: ByteArray,
        pixelCount: SizeT,
        rgbOut: ByteArray,
        rgbOutSize: SizeT,
    ): Int

    fun colorocket_img_rgb_to_cmyk_planes(
        rgbIn: ByteArray,
        width: Int,
        height: Int,
        outC: ByteArray,
        outM: ByteArray,
        outY: ByteArray,
        outK: ByteArray,
        planeSize: SizeT,
    ): Int

    fun colorocket_img_rgb_to_cmy_planes(
        rgbIn: ByteArray,
        width: Int,
        height: Int,
        outC: ByteArray,
        outM: ByteArray,
        outY: ByteArray,
        planeSize: SizeT,
    ): Int

    fun colorocket_img_rgb_to_mono_darkness(
        rgbIn: ByteArray,
        width: Int,
        height: Int,
        outK: ByteArray,
        outSize: SizeT,
    ): Int

    fun colorocket_img_vertical_line_beautify(
        rgbaIn: ByteArray,
        width: Int,
        height: Int,
        rgbaOut: ByteArray,
        rgbaOutSize: SizeT,
    ): Int

    fun colorocket_img_canvas_geometry(
        req: NativeCanvasGeometryRequest,
        outGeom: NativeCanvasGeometry,
    ): Int

    fun colorocket_img_exif_orientation(
        data: ByteArray,
        size: SizeT,
        orientation: IntByReference,
    ): Int

    fun colorocket_img_apply_orientation(
        rgb: ByteArray,
        w: Int,
        h: Int,
        orientation: Int,
        out: ByteArray,
        outSize: SizeT,
        outW: IntByReference,
        outH: IntByReference,
    ): Int

    // Halftoning & Bit Packing (4)
    fun colorocket_halftone_dither(
        algo: Int,
        bufIn: ByteArray,
        width: Int,
        height: Int,
        channels: Byte,
        threshold: Byte,
        bufOut: ByteArray,
        bufOutSize: SizeT,
    ): Int

    fun colorocket_halftone_dither_strip(
        algo: Int,
        bufIn: ByteArray,
        width: Int,
        rows: Int,
        hasNextRow: Int,
        channels: Byte,
        threshold: Byte,
        rowOffset: Int,
        carryErrRow: IntArray?,
        carryErrLen: SizeT,
        bufOut: ByteArray,
        bufOutSize: SizeT,
    ): Int

    fun colorocket_halftone_pack_bits_msb(
        channelIn: ByteArray,
        width: Int,
        rows: Int,
        threshold: Byte,
        outPlane: NativePackedBitPlane,
    ): Int

    fun colorocket_halftone_unpack_bits_msb(
        plane: NativePackedBitPlane,
        width: Int,
        outChannel: ByteArray,
        outSize: SizeT,
    ): Int

    // Print Compression Codecs (4)
    fun colorocket_codec_t82_encode_band(
        packedBits: ByteArray,
        packedLen: SizeT,
        alignedWidth: Int,
        rows: Int,
        options: Int,
        outBuf: NativeBuffer,
    ): Int

    fun colorocket_codec_t82_decode_band(
        jbigPayload: ByteArray,
        jbigLen: SizeT,
        alignedWidth: Int,
        rows: Int,
        options: Int,
        outPacked: ByteArray,
        outSize: SizeT,
    ): Int

    fun colorocket_codec_lzo1x_compress(
        input: ByteArray,
        inputLen: SizeT,
        outBuf: NativeBuffer,
    ): Int

    fun colorocket_codec_lzo1x_decompress(
        input: ByteArray,
        inputLen: SizeT,
        expectedLen: SizeT,
        outBuf: ByteArray,
        outSize: SizeT,
    ): Int

    // Sublimation Planes (5)
    fun colorocket_sublim_encode_ymc(
        rgba: ByteArray,
        width: Int,
        height: Int,
        outY: ByteArray,
        outM: ByteArray,
        outC: ByteArray,
        planeSize: SizeT,
    ): Int

    fun colorocket_sublim_encode_k_plane(
        gray: ByteArray,
        width: Int,
        height: Int,
        outBuf: NativeBuffer,
    ): Int

    fun colorocket_sublim_encode_o_plane(
        spec: NativeRibbonPlaneSpec,
        outBuf: NativeBuffer,
    ): Int

    fun colorocket_sublim_encode_s_plane(
        gray: ByteArray,
        grayLen: SizeT,
        spec: NativeRibbonPlaneSpec,
        outBuf: NativeBuffer,
    ): Int

    fun colorocket_sublim_encode_w_plane(
        gray: ByteArray,
        grayLen: SizeT,
        spec: NativeRibbonPlaneSpec,
        outBuf: NativeBuffer,
    ): Int

    // Proprietary Thermal rgb2cmy (13)
    fun colorocket_thermal_options_init(opt: NativeThermalOptions)
    fun colorocket_thermal_options_init_ex(opt: NativeThermalOptions, structSize: SizeT)
    fun colorocket_thermal_create(opt: NativeThermalOptions): Pointer?

    fun colorocket_thermal_create_ex(
        opt: NativeThermalOptions,
        srcIcc: Pointer?,
        srcIccSize: SizeT,
        dstIcc: Pointer?,
        dstIccSize: SizeT,
        outEngine: PointerByReference,
    ): Int

    fun colorocket_thermal_create_with_backend(
        opt: NativeThermalOptions,
        srcIcc: Pointer?,
        srcIccSize: SizeT,
        dstIcc: Pointer?,
        dstIccSize: SizeT,
        backend: Int,
        outEngine: PointerByReference,
    ): Int

    fun colorocket_thermal_destroy(engine: Pointer)
    fun colorocket_thermal_describe(engine: Pointer): String
    fun colorocket_thermal_notes(engine: Pointer): String

    fun colorocket_thermal_out_size(
        engine: Pointer,
        inW: Int,
        inH: Int,
        outW: IntByReference,
        outH: IntByReference,
    ): Int

    fun colorocket_thermal_run(
        engine: Pointer,
        rgb: ByteArray,
        w: Int,
        h: Int,
        out: ByteArray,
        outSize: SizeT,
        outW: IntByReference,
        outH: IntByReference,
    ): Int

    fun colorocket_thermal_run_ex(
        engine: Pointer,
        pixels: ByteArray,
        w: Int,
        h: Int,
        stride: SizeT,
        pixelFormat: Int,
        out: ByteArray,
        outSize: SizeT,
        outW: IntByReference,
        outH: IntByReference,
    ): Int

    fun colorocket_thermal_preview(
        engine: Pointer,
        planes: ByteArray,
        w: Int,
        h: Int,
        rgbOut: ByteArray,
        rgbOutSize: SizeT,
        methodBuf: ByteArray?,
        methodBufSize: SizeT,
    ): Int

    fun colorocket_thermal_convert(
        opt: NativeThermalOptions,
        rgb: ByteArray,
        w: Int,
        h: Int,
        out: ByteArray,
        outSize: SizeT,
        outW: IntByReference,
        outH: IntByReference,
    ): Int

    companion object {
        const val OK = 0
        const val MAX_NUP_SLOTS = 64

        fun load(libraryPath: String? = null): ColorocketNative {
            val target = libraryPath?.takeIf { it.isNotBlank() }
                ?: System.getenv("COLOROCKET_LIB_PATH")?.takeIf { it.isNotBlank() }
                ?: "colorocket"
            return Native.load(target, ColorocketNative::class.java)
        }
    }
}

// MARK: - Managed Data Models

data class ProfileInfo(
    val colorspace: String,
    val deviceClass: String,
    val pcs: String,
    val description: String,
    val channels: Int,
)

data class PreviewImage(
    val rgb: ByteArray,
    val width: Int,
    val height: Int,
    val method: String,
)

data class CmykPlanes(
    val c: ByteArray,
    val m: ByteArray,
    val y: ByteArray,
    val k: ByteArray,
    val width: Int,
    val height: Int,
)

data class CmyPlanes(
    val c: ByteArray,
    val m: ByteArray,
    val y: ByteArray,
    val width: Int,
    val height: Int,
)

data class YmcPlanes(
    val y: ByteArray,
    val m: ByteArray,
    val c: ByteArray,
    val width: Int,
    val height: Int,
)

data class PackedBitPlane(
    val packedBits: ByteArray,
    val alignedWidth: Int,
    val stride: Int,
    val rows: Int,
    val dotCount: Int = 0,
)

data class CanvasRect(
    val x: Int,
    val y: Int,
    val width: Int,
    val height: Int,
)

data class CanvasGeometryRequest(
    val paperWidthMm: Double,
    val paperHeightMm: Double,
    val dpiX: Int,
    val dpiY: Int,
    val borderless: Boolean = false,
    val nup: Int = 1,
    val srcWidth: Int = 0,
    val srcHeight: Int = 0,
    val roundPageDims: Boolean = false,
)

data class CanvasGeometry(
    val pageWidthPx: Int,
    val pageHeightPx: Int,
    val alignedWidthPx: Int,
    val canvasWidthPx: Int,
    val canvasHeightPx: Int,
    val nupCols: Int,
    val nupRows: Int,
    val nupSlots: Int,
    val printableRect: CanvasRect,
    val slotRects: List<CanvasRect>,
    val rotateSource: Boolean,
)

data class RibbonPlaneSpec(
    val printSide: Int,
    val width: Int,
    val height: Int,
    val ribbonType: Int,
    val printMode: Int,
    val halfOffset: Int = 0,
) {
    internal fun toNative(): NativeRibbonPlaneSpec = NativeRibbonPlaneSpec().also {
        it.print_side = printSide
        it.width = width
        it.height = height
        it.ribbon_type = ribbonType
        it.print_mode = printMode
        it.half_offset = halfOffset
    }
}

data class ThermalOutput(
    val planes: ByteArray,
    val width: Int,
    val height: Int,
    val notes: String,
) {
    val planeSize: Int get() = width * height
}

// MARK: - Registry & Loader Configuration

data class ColorocketConfig(
    val version: String = ColorocketRegistry.DEFAULT_VERSION,
    val variant: String = ColorocketRegistry.DEFAULT_VARIANT,
    val registry: String? = null,
    val libraryPath: String? = null,
)

object ColorocketRegistry {
    const val DEFAULT_REGISTRY = "https://github.com/prtmax/colorocket/releases/download"
    const val DEFAULT_NATIVE_VERSION = "2.0.2"
    const val DEFAULT_VERSION = DEFAULT_NATIVE_VERSION
    const val DEFAULT_VARIANT = "moxcms"

    fun resolve(registry: String? = null): String {
        val base = registry?.takeIf { it.isNotBlank() }
            ?: System.getenv("COLOROCKET_REGISTRY")?.takeIf { it.isNotBlank() }
            ?: DEFAULT_REGISTRY
        return base.trimEnd('/')
    }

    fun resolveVariant(variant: String? = null): String {
        val v = (variant?.takeIf { it.isNotBlank() }
            ?: System.getenv("COLOROCKET_VARIANT")?.takeIf { it.isNotBlank() }
            ?: DEFAULT_VARIANT).trim().lowercase()
        require(v == "moxcms" || v == "lcms2" || v == "dual") {
            "Unsupported COLOROCKET_VARIANT '$v'. Expected moxcms, lcms2, or dual."
        }
        return v
    }

    fun resolveVersion(version: String? = null): String {
        val v = (version?.takeIf { it.isNotBlank() }
            ?: System.getenv("COLOROCKET_NATIVE_VERSION")?.takeIf { it.isNotBlank() }
            ?: DEFAULT_NATIVE_VERSION).trim()
        return v.removePrefix("v")
    }

    fun artifactUrl(
        version: String? = null,
        platform: String,
        arch: String,
        variant: String? = null,
        registry: String? = null,
    ): String {
        val ver = resolveVersion(version)
        val v = resolveVariant(variant)
        val ext = if (platform.equals("windows", ignoreCase = true)) "zip" else "tar.gz"
        return "${resolve(registry)}/v$ver/colorocket-v$ver-$platform-$arch-$v.$ext"
    }
}

// MARK: - Internal Helpers

private fun cStringBytes(bytes: ByteArray): String {
    val nul = bytes.indexOf(0.toByte())
    val len = if (nul < 0) bytes.size else nul
    return if (len == 0) "" else String(bytes, 0, len, StandardCharsets.UTF_8)
}

private fun checkRc(lib: ColorocketNative, rc: Int) {
    if (rc != ColorocketNative.OK) {
        throw ColorocketException(rc, lib.colorocket_last_error())
    }
}

private fun copyAndFreeBuffer(lib: ColorocketNative, buf: NativeBuffer): ByteArray {
    return try {
        val ptr = buf.data
        val len = buf.len.toInt()
        if (ptr == null || len <= 0) ByteArray(0) else ptr.getByteArray(0L, len)
    } finally {
        lib.colorocket_buffer_free(buf)
    }
}

// MARK: - Unified Root Handle (`Colorocket`) & 6 Isolated Namespaces

class Colorocket private constructor(
    private val lib: ColorocketNative,
    val config: ColorocketConfig,
) {
    val color: ColorNamespace = ColorNamespace(lib)
    val image: ImageNamespace = ImageNamespace(lib)
    val halftone: HalftoneNamespace = HalftoneNamespace(lib)
    val codec: CodecNamespace = CodecNamespace(lib)
    val sublimation: SublimationNamespace = SublimationNamespace(lib)
    val thermal: ThermalNamespace = ThermalNamespace(lib)

    fun version(): String = lib.colorocket_version()
    fun lastError(): String = lib.colorocket_last_error()
    fun lastErrorCode(): Int = lib.colorocket_last_error_code()

    fun moduleDir(): String {
        val buf = ByteArray(4096)
        checkRc(lib, lib.colorocket_module_dir(buf, buf.size))
        return cStringBytes(buf)
    }

    companion object {
        @JvmStatic
        @JvmOverloads
        fun open(config: ColorocketConfig = ColorocketConfig()): Colorocket {
            return Colorocket(ColorocketNative.load(config.libraryPath), config)
        }
    }
}

// MARK: - 1. Color Namespace (`colorocket_icc_*`)

class ColorNamespace internal constructor(private val lib: ColorocketNative) {
    fun probeProfile(iccData: ByteArray, backend: IccBackend = IccBackend.DEFAULT): ProfileInfo {
        val raw = NativeProfileInfo()
        checkRc(lib, lib.colorocket_icc_probe(iccData, SizeT(iccData.size.toLong()), backend.value, raw))
        return ProfileInfo(
            colorspace = cStringBytes(raw.colorspace),
            deviceClass = cStringBytes(raw.device_class),
            pcs = cStringBytes(raw.pcs),
            description = cStringBytes(raw.description),
            channels = raw.channels,
        )
    }

    fun iccTransformRgba(
        srcIcc: ByteArray? = null,
        dstIcc: ByteArray,
        rgbaIn: ByteArray,
        width: Int,
        height: Int,
        intent: IccIntent = IccIntent.PERCEPTUAL,
        bpc: Boolean = true,
        backend: IccBackend = IccBackend.DEFAULT,
    ): ByteArray {
        val out = ByteArray(width * height * 4)
        checkRc(
            lib,
            lib.colorocket_icc_transform_rgba(
                srcIcc,
                SizeT((srcIcc?.size ?: 0).toLong()),
                dstIcc,
                SizeT(dstIcc.size.toLong()),
                rgbaIn,
                width,
                height,
                intent.value,
                if (bpc) 1 else 0,
                backend.value,
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }

    fun cmyToSrgbPreview(
        dstIcc: ByteArray? = null,
        c: ByteArray,
        m: ByteArray,
        y: ByteArray,
        width: Int,
        height: Int,
        backend: IccBackend = IccBackend.DEFAULT,
    ): PreviewImage {
        val rgbOut = ByteArray(width * height * 3)
        val methodBuf = ByteArray(64)
        checkRc(
            lib,
            lib.colorocket_icc_cmy_to_srgb_preview(
                dstIcc,
                SizeT((dstIcc?.size ?: 0).toLong()),
                c,
                m,
                y,
                width,
                height,
                backend.value,
                rgbOut,
                SizeT(rgbOut.size.toLong()),
                methodBuf,
                SizeT(methodBuf.size.toLong()),
            )
        )
        return PreviewImage(rgbOut, width, height, cStringBytes(methodBuf))
    }
}

// MARK: - 2. Image Namespace (`colorocket_img_*`)

class ImageNamespace internal constructor(private val lib: ColorocketNative) {
    fun rgbaToRgbWhite(rgbaIn: ByteArray, pixelCount: Int): ByteArray {
        val out = ByteArray(pixelCount * 3)
        checkRc(
            lib,
            lib.colorocket_img_rgba_to_rgb_white(
                rgbaIn,
                SizeT(pixelCount.toLong()),
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }

    fun rgbToCmykPlanes(rgbIn: ByteArray, width: Int, height: Int): CmykPlanes {
        val planeSize = width * height
        val c = ByteArray(planeSize)
        val m = ByteArray(planeSize)
        val y = ByteArray(planeSize)
        val k = ByteArray(planeSize)
        checkRc(
            lib,
            lib.colorocket_img_rgb_to_cmyk_planes(
                rgbIn, width, height, c, m, y, k, SizeT(planeSize.toLong())
            )
        )
        return CmykPlanes(c, m, y, k, width, height)
    }

    fun rgbToCmyPlanes(rgbIn: ByteArray, width: Int, height: Int): CmyPlanes {
        val planeSize = width * height
        val c = ByteArray(planeSize)
        val m = ByteArray(planeSize)
        val y = ByteArray(planeSize)
        checkRc(
            lib,
            lib.colorocket_img_rgb_to_cmy_planes(
                rgbIn, width, height, c, m, y, SizeT(planeSize.toLong())
            )
        )
        return CmyPlanes(c, m, y, width, height)
    }

    fun rgbToMonoDarkness(rgbIn: ByteArray, width: Int, height: Int): ByteArray {
        val out = ByteArray(width * height)
        checkRc(
            lib,
            lib.colorocket_img_rgb_to_mono_darkness(
                rgbIn, width, height, out, SizeT(out.size.toLong())
            )
        )
        return out
    }

    fun verticalLineBeautify(rgbaIn: ByteArray, width: Int, height: Int): ByteArray {
        val out = ByteArray(width * height * 4)
        checkRc(
            lib,
            lib.colorocket_img_vertical_line_beautify(
                rgbaIn, width, height, out, SizeT(out.size.toLong())
            )
        )
        return out
    }

    fun computeCanvasGeometry(request: CanvasGeometryRequest): CanvasGeometry {
        val rawReq = NativeCanvasGeometryRequest().also {
            it.paper_width_mm = request.paperWidthMm
            it.paper_height_mm = request.paperHeightMm
            it.dpi_x = request.dpiX
            it.dpi_y = request.dpiY
            it.borderless = if (request.borderless) 1 else 0
            it.nup = request.nup
            it.src_width = request.srcWidth
            it.src_height = request.srcHeight
            it.round_page_dims = if (request.roundPageDims) 1 else 0
        }
        val rawOut = NativeCanvasGeometry()
        checkRc(lib, lib.colorocket_img_canvas_geometry(rawReq, rawOut))
        val count = rawOut.slot_count.coerceIn(0, ColorocketNative.MAX_NUP_SLOTS)
        val slots = (0 until count).map { i ->
            val r = rawOut.slot_rects[i]
            CanvasRect(r.x, r.y, r.width, r.height)
        }
        return CanvasGeometry(
            pageWidthPx = rawOut.page_width_px,
            pageHeightPx = rawOut.page_height_px,
            alignedWidthPx = rawOut.aligned_width_px,
            canvasWidthPx = rawOut.canvas_width_px,
            canvasHeightPx = rawOut.canvas_height_px,
            nupCols = rawOut.nup_cols,
            nupRows = rawOut.nup_rows,
            nupSlots = rawOut.nup_slots,
            printableRect = CanvasRect(
                rawOut.printable_rect.x,
                rawOut.printable_rect.y,
                rawOut.printable_rect.width,
                rawOut.printable_rect.height,
            ),
            slotRects = slots,
            rotateSource = rawOut.rotate_source != 0,
        )
    }

    fun exifOrientation(data: ByteArray): Int {
        val ori = IntByReference(1)
        checkRc(lib, lib.colorocket_img_exif_orientation(data, SizeT(data.size.toLong()), ori))
        return ori.value
    }

    fun applyOrientation(rgb: ByteArray, width: Int, height: Int, orientation: Int): Triple<ByteArray, Int, Int> {
        val out = ByteArray(width * height * 3)
        val ow = IntByReference()
        val oh = IntByReference()
        checkRc(
            lib,
            lib.colorocket_img_apply_orientation(
                rgb, width, height, orientation, out, SizeT(out.size.toLong()), ow, oh
            )
        )
        return Triple(out, ow.value, oh.value)
    }
}

// MARK: - 3. Halftone Namespace (`colorocket_halftone_*`)

class HalftoneNamespace internal constructor(private val lib: ColorocketNative) {
    fun dither(
        algo: DitherAlgorithm,
        bufIn: ByteArray,
        width: Int,
        height: Int,
        channels: Int,
        threshold: Int = 128,
    ): ByteArray {
        val out = ByteArray(width * height * channels)
        checkRc(
            lib,
            lib.colorocket_halftone_dither(
                algo.value,
                bufIn,
                width,
                height,
                channels.toByte(),
                threshold.toByte(),
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }

    fun ditherStrip(
        algo: DitherAlgorithm,
        bufIn: ByteArray,
        width: Int,
        rows: Int,
        hasNextRow: Boolean,
        channels: Int,
        threshold: Int = 128,
        rowOffset: Int = 0,
        carryErrRow: IntArray? = null,
    ): ByteArray {
        val totalRows = rows + if (hasNextRow) 1 else 0
        val out = ByteArray(totalRows * width * channels)
        checkRc(
            lib,
            lib.colorocket_halftone_dither_strip(
                algo.value,
                bufIn,
                width,
                rows,
                if (hasNextRow) 1 else 0,
                channels.toByte(),
                threshold.toByte(),
                rowOffset,
                carryErrRow,
                SizeT((carryErrRow?.size ?: 0).toLong()),
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }

    fun packBitsMsb(
        channelIn: ByteArray,
        width: Int,
        rows: Int,
        threshold: Int = 128,
    ): PackedBitPlane {
        val raw = NativePackedBitPlane()
        val rc = lib.colorocket_halftone_pack_bits_msb(channelIn, width, rows, threshold.toByte(), raw)
        val freeBuf = NativeBuffer().also {
            it.data = raw.packed_bits.data
            it.len = raw.packed_bits.len
        }
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(freeBuf)
            checkRc(lib, rc)
        }
        val bytes = copyAndFreeBuffer(lib, freeBuf)
        return PackedBitPlane(
            packedBits = bytes,
            alignedWidth = raw.aligned_width,
            stride = raw.stride,
            rows = raw.rows,
            dotCount = raw.dot_count,
        )
    }

    fun unpackBitsMsb(plane: PackedBitPlane, width: Int): ByteArray {
        val out = ByteArray(width * plane.rows)
        val mem = if (plane.packedBits.isNotEmpty()) {
            Memory(plane.packedBits.size.toLong()).apply {
                write(0L, plane.packedBits, 0, plane.packedBits.size)
            }
        } else {
            null
        }
        val raw = NativePackedBitPlane().also {
            it.packed_bits.data = mem
            it.packed_bits.len = SizeT(plane.packedBits.size.toLong())
            it.aligned_width = plane.alignedWidth
            it.stride = plane.stride
            it.rows = plane.rows
            it.dot_count = plane.dotCount
        }
        checkRc(lib, lib.colorocket_halftone_unpack_bits_msb(raw, width, out, SizeT(out.size.toLong())))
        return out
    }
}

// MARK: - 4. Codec Namespace (`colorocket_codec_*`)

class CodecNamespace internal constructor(private val lib: ColorocketNative) {
    fun t82EncodeBand(
        packedBits: ByteArray,
        alignedWidth: Int,
        rows: Int,
        options: Int = T82Options.DEFAULT,
    ): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_codec_t82_encode_band(
            packedBits,
            SizeT(packedBits.size.toLong()),
            alignedWidth,
            rows,
            options,
            outBuf,
        )
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }

    fun t82DecodeBand(
        jbigPayload: ByteArray,
        alignedWidth: Int,
        rows: Int,
        options: Int = T82Options.DEFAULT,
    ): ByteArray {
        val out = ByteArray((alignedWidth / 8) * rows)
        checkRc(
            lib,
            lib.colorocket_codec_t82_decode_band(
                jbigPayload,
                SizeT(jbigPayload.size.toLong()),
                alignedWidth,
                rows,
                options,
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }

    fun lzo1xCompress(input: ByteArray): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_codec_lzo1x_compress(input, SizeT(input.size.toLong()), outBuf)
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }

    fun lzo1xDecompress(input: ByteArray, expectedLen: Int): ByteArray {
        val out = ByteArray(expectedLen)
        checkRc(
            lib,
            lib.colorocket_codec_lzo1x_decompress(
                input,
                SizeT(input.size.toLong()),
                SizeT(expectedLen.toLong()),
                out,
                SizeT(out.size.toLong()),
            )
        )
        return out
    }
}

// MARK: - 5. Sublimation Namespace (`colorocket_sublim_*`)

class SublimationNamespace internal constructor(private val lib: ColorocketNative) {
    fun encodeYmc(rgba: ByteArray, width: Int, height: Int): YmcPlanes {
        val planeSize = width * height
        val y = ByteArray(planeSize)
        val m = ByteArray(planeSize)
        val c = ByteArray(planeSize)
        checkRc(
            lib,
            lib.colorocket_sublim_encode_ymc(
                rgba, width, height, y, m, c, SizeT(planeSize.toLong())
            )
        )
        return YmcPlanes(y, m, c, width, height)
    }

    fun encodeKPlane(gray: ByteArray, width: Int, height: Int): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_sublim_encode_k_plane(gray, width, height, outBuf)
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }

    fun encodeOPlane(spec: RibbonPlaneSpec): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_sublim_encode_o_plane(spec.toNative(), outBuf)
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }

    fun encodeSPlane(gray: ByteArray, spec: RibbonPlaneSpec): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_sublim_encode_s_plane(gray, SizeT(gray.size.toLong()), spec.toNative(), outBuf)
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }

    fun encodeWPlane(gray: ByteArray, spec: RibbonPlaneSpec): ByteArray {
        val outBuf = NativeBuffer()
        val rc = lib.colorocket_sublim_encode_w_plane(gray, SizeT(gray.size.toLong()), spec.toNative(), outBuf)
        if (rc != ColorocketNative.OK) {
            lib.colorocket_buffer_free(outBuf)
            checkRc(lib, rc)
        }
        return copyAndFreeBuffer(lib, outBuf)
    }
}

// MARK: - 6. Thermal Namespace (`colorocket_thermal_*`)

class ThermalNamespace internal constructor(private val lib: ColorocketNative) {
    fun defaultOptions(): NativeThermalOptions {
        val opt = NativeThermalOptions()
        lib.colorocket_thermal_options_init_ex(opt, SizeT(opt.size().toLong()))
        return opt
    }

    fun createEngine(
        options: NativeThermalOptions = defaultOptions(),
        srcIcc: ByteArray? = null,
        dstIcc: ByteArray? = null,
        backend: IccBackend = IccBackend.DEFAULT,
    ): ColorocketThermalEngine {
        val srcMem = srcIcc?.takeIf { it.isNotEmpty() }?.let { bytes ->
            Memory(bytes.size.toLong()).apply { write(0L, bytes, 0, bytes.size) }
        }
        val dstMem = dstIcc?.takeIf { it.isNotEmpty() }?.let { bytes ->
            Memory(bytes.size.toLong()).apply { write(0L, bytes, 0, bytes.size) }
        }
        if (backend == IccBackend.DEFAULT && srcMem == null && dstMem == null) {
            val ptr = lib.colorocket_thermal_create(options)
                ?: throw ColorocketException(lib.colorocket_last_error_code(), lib.colorocket_last_error())
            return ColorocketThermalEngine(lib, ptr)
        }
        val outPtr = PointerByReference()
        val rc = if (backend == IccBackend.DEFAULT) {
            lib.colorocket_thermal_create_ex(
                options,
                srcMem,
                SizeT((srcIcc?.size ?: 0).toLong()),
                dstMem,
                SizeT((dstIcc?.size ?: 0).toLong()),
                outPtr,
            )
        } else {
            lib.colorocket_thermal_create_with_backend(
                options,
                srcMem,
                SizeT((srcIcc?.size ?: 0).toLong()),
                dstMem,
                SizeT((dstIcc?.size ?: 0).toLong()),
                backend.value,
                outPtr,
            )
        }
        checkRc(lib, rc)
        return ColorocketThermalEngine(lib, outPtr.value)
    }

    fun convert(
        options: NativeThermalOptions = defaultOptions(),
        rgb: ByteArray,
        width: Int,
        height: Int,
    ): ThermalOutput {
        val guessW = if (options.fit_enabled != 0) options.frame_width else width
        val guessH = if (options.fit_enabled != 0) options.frame_height else height
        val cap = maxOf(guessW * guessH, width * height) * 3
        val out = ByteArray(cap)
        val aw = IntByReference()
        val ah = IntByReference()
        checkRc(
            lib,
            lib.colorocket_thermal_convert(
                options, rgb, width, height, out, SizeT(out.size.toLong()), aw, ah
            )
        )
        val exact = aw.value * ah.value * 3
        val trimmed = if (out.size == exact) out else out.copyOf(exact)
        return ThermalOutput(trimmed, aw.value, ah.value, "")
    }
}

class ColorocketThermalEngine internal constructor(
    private val lib: ColorocketNative,
    private var handle: Pointer?,
) : Closeable {

    val describe: String
        get() = handle?.let { lib.colorocket_thermal_describe(it) } ?: ""

    val notes: String
        get() = handle?.let { lib.colorocket_thermal_notes(it) } ?: ""

    fun outSize(width: Int, height: Int): Pair<Int, Int> {
        val h = requireHandle()
        val ow = IntByReference()
        val oh = IntByReference()
        checkRc(lib, lib.colorocket_thermal_out_size(h, width, height, ow, oh))
        return ow.value to oh.value
    }

    fun run(rgb: ByteArray, width: Int, height: Int): ThermalOutput {
        val h = requireHandle()
        val (ow, oh) = outSize(width, height)
        val out = ByteArray(ow * oh * 3)
        val actualW = IntByReference()
        val actualH = IntByReference()
        checkRc(
            lib,
            lib.colorocket_thermal_run(
                h, rgb, width, height, out, SizeT(out.size.toLong()), actualW, actualH
            )
        )
        return ThermalOutput(out, actualW.value, actualH.value, notes)
    }

    fun runEx(
        pixels: ByteArray,
        width: Int,
        height: Int,
        stride: Long = 0L,
        format: PixelFormat = PixelFormat.RGB8,
    ): ThermalOutput {
        val h = requireHandle()
        val (ow, oh) = outSize(width, height)
        val out = ByteArray(ow * oh * 3)
        val actualW = IntByReference()
        val actualH = IntByReference()
        checkRc(
            lib,
            lib.colorocket_thermal_run_ex(
                h, pixels, width, height, SizeT(stride), format.value,
                out, SizeT(out.size.toLong()), actualW, actualH
            )
        )
        return ThermalOutput(out, actualW.value, actualH.value, notes)
    }

    fun preview(output: ThermalOutput): PreviewImage =
        preview(output.planes, output.width, output.height)

    fun preview(planes: ByteArray, width: Int, height: Int): PreviewImage {
        val h = requireHandle()
        val rgbOut = ByteArray(width * height * 3)
        val methodBuf = ByteArray(64)
        checkRc(
            lib,
            lib.colorocket_thermal_preview(
                h,
                planes,
                width,
                height,
                rgbOut,
                SizeT(rgbOut.size.toLong()),
                methodBuf,
                SizeT(methodBuf.size.toLong()),
            )
        )
        return PreviewImage(rgbOut, width, height, cStringBytes(methodBuf))
    }

    override fun close() {
        handle?.let {
            lib.colorocket_thermal_destroy(it)
            handle = null
        }
    }

    private fun requireHandle(): Pointer =
        handle ?: throw IllegalStateException("ColorocketThermalEngine has been closed")
}
