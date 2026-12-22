using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;

namespace Prtmax.Colorocket
{
    public enum ColorocketErrorCode : int
    {
        Ok = 0,
        Arg = 1,
        Buffer = 2,
        Config = 3,
        Run = 4,
        Io = 5,
        Codec = 6,
    }

    public enum PixelFormat : int
    {
        Rgb8 = 0,
        Rgba8 = 1,
        Bgra8 = 2,
        Rgbx8 = 3,
    }

    public enum IccBackend : int
    {
        Default = 0,
        Moxcms = 1,
        Lcms2 = 2,
    }

    public enum IccIntent : int
    {
        Perceptual = 0,
        RelativeColorimetric = 1,
        Saturation = 2,
        AbsoluteColorimetric = 3,
    }

    public enum BlackMode : int
    {
        Fold = 0,
        Drop = 1,
    }

    public enum FitBasis : int
    {
        Height = 0,
        Width = 1,
    }

    public enum ThermalMode : int
    {
        Additive = 0,
        Relative = 1,
    }

    public enum DitherAlgorithm : int
    {
        Threshold = 0,
        FloydSteinberg = 1,
        VendorRgbLut = 2,
        VendorMonoSerpentine = 3,
        Bayer8x8Inkjet = 4,
        Bayer8x8Sublimation = 5,
        TextLineEnhance = 6,
    }

    [Flags]
    public enum T82Options : uint
    {
        None = 0,
        Tpbon = 8,
        Lrltwo = 64,
        Default = 72,
    }

    public sealed class ColorocketException : Exception
    {
        public int Code { get; }

        public ColorocketException(int code, string message)
            : base($"[colorocket error {code}] {message}")
        {
            Code = code;
        }
    }

    // MARK: - Native C ABI Structs (matching colorocket.h v2.0.3)

    [StructLayout(LayoutKind.Sequential)]
    internal struct NativeBuffer
    {
        public IntPtr Data;
        public UIntPtr Len;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct NativePackedBitPlane
    {
        public NativeBuffer PackedBits;
        public uint AlignedWidth;
        public uint Stride;
        public uint Rows;
        public uint DotCount;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal unsafe struct NativeProfileInfo
    {
        public fixed byte Colorspace[16];
        public fixed byte DeviceClass[16];
        public fixed byte Pcs[16];
        public fixed byte Description[256];
        public uint Channels;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct NativeCanvasGeometryRequest
    {
        public double PaperWidthMm;
        public double PaperHeightMm;
        public int DpiX;
        public int DpiY;
        public int Borderless;
        public int Nup;
        public int SrcWidth;
        public int SrcHeight;
        public int RoundPageDims;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct NativeCanvasRect
    {
        public int X;
        public int Y;
        public int Width;
        public int Height;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal unsafe struct NativeCanvasGeometry
    {
        public int PageWidthPx;
        public int PageHeightPx;
        public int AlignedWidthPx;
        public int CanvasWidthPx;
        public int CanvasHeightPx;
        public int NupCols;
        public int NupRows;
        public int NupSlots;
        public NativeCanvasRect PrintableRect;
        public uint SlotCount;
        public fixed int SlotRects[64 * 4];
        public int RotateSource;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct NativeRibbonPlaneSpec
    {
        public int PrintSide;
        public uint Width;
        public uint Height;
        public int RibbonType;
        public int PrintMode;
        public int HalfOffset;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct NativeThermal
    {
        public int Enabled;
        public int Mode;
        public double Weight;
        public double KeepRatio;
        public double Up3;
        public double Up2;
        public double Up2s;
        public double Up1;
        public double Up1s;
        public double Cur;
        public double Dn;
    }

    [StructLayout(LayoutKind.Sequential)]
    public unsafe struct NativeThermalOptions
    {
        public uint StructSize;
        public uint AbiVersion;

        public int FrameWidth;
        public int FrameHeight;
        public int FitEnabled;
        public int FitBasis;
        public int RotateLandscape;
        public fixed byte PaperRgb[3];
        public byte Reserved0;

        public int SharpenEnabled;
        public int SharpenRadius;
        public int SharpenThreshold;
        public double SharpenAmount;
        public double SharpenSigma;

        public IntPtr SrcProfile;
        public IntPtr DstProfile;
        public int Intent;
        public int BlackPointCompensation;
        public int NoPrecalc;
        public int BlackMode;
        public fixed double BlackWeight[3];

        public int LutEnabled;
        public fixed int ChannelOrder[3];
        public IntPtr LutFile;

        public NativeThermal Thermal0;
        public NativeThermal Thermal1;
        public NativeThermal Thermal2;
    }

    // MARK: - P/Invoke Bindings (All 42 C ABI Symbols)

    internal static class NativeMethods
    {
        internal const string LibName = "colorocket";
        internal const int Ok = 0;
        internal const int MaxNupSlots = 64;

        // Core / Memory (5)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern IntPtr colorocket_version();

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern IntPtr colorocket_last_error();

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_last_error_code();

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_module_dir(byte[] buf, int bufSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern void colorocket_buffer_free(ref NativeBuffer buf);

        // General ICC (3)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_icc_probe(
            byte[] iccData,
            UIntPtr iccLen,
            int backend,
            out NativeProfileInfo outInfo);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_icc_transform_rgba(
            byte[] srcIcc,
            UIntPtr srcIccLen,
            byte[] dstIcc,
            UIntPtr dstIccLen,
            byte[] rgbaIn,
            uint width,
            uint height,
            int intent,
            int bpc,
            int backend,
            byte[] rgbaOut,
            UIntPtr rgbaOutSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_icc_cmy_to_srgb_preview(
            byte[] dstIcc,
            UIntPtr dstIccLen,
            byte[] c,
            byte[] m,
            byte[] y,
            uint width,
            uint height,
            int backend,
            byte[] rgbOut,
            UIntPtr rgbOutSize,
            byte[] methodBuf,
            UIntPtr methodBufSize);

        // General Image & Geometry (8)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_rgba_to_rgb_white(
            byte[] rgbaIn,
            UIntPtr pixelCount,
            byte[] rgbOut,
            UIntPtr rgbOutSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_rgb_to_cmyk_planes(
            byte[] rgbIn,
            uint width,
            uint height,
            byte[] outC,
            byte[] outM,
            byte[] outY,
            byte[] outK,
            UIntPtr planeSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_rgb_to_cmy_planes(
            byte[] rgbIn,
            uint width,
            uint height,
            byte[] outC,
            byte[] outM,
            byte[] outY,
            UIntPtr planeSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_rgb_to_mono_darkness(
            byte[] rgbIn,
            uint width,
            uint height,
            byte[] outK,
            UIntPtr outSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_vertical_line_beautify(
            byte[] rgbaIn,
            uint width,
            uint height,
            byte[] rgbaOut,
            UIntPtr rgbaOutSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_canvas_geometry(
            ref NativeCanvasGeometryRequest req,
            out NativeCanvasGeometry outGeom);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_exif_orientation(
            byte[] data,
            UIntPtr size,
            out int orientation);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_img_apply_orientation(
            byte[] rgb,
            int w,
            int h,
            int orientation,
            byte[] output,
            UIntPtr outSize,
            out int outW,
            out int outH);

        // Halftoning & Bit Packing (4)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_halftone_dither(
            int algo,
            byte[] bufIn,
            uint width,
            uint height,
            byte channels,
            byte threshold,
            byte[] bufOut,
            UIntPtr bufOutSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_halftone_dither_strip(
            int algo,
            byte[] bufIn,
            uint width,
            uint rows,
            int hasNextRow,
            byte channels,
            byte threshold,
            uint rowOffset,
            int[] carryErrRow,
            UIntPtr carryErrLen,
            byte[] bufOut,
            UIntPtr bufOutSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_halftone_pack_bits_msb(
            byte[] channelIn,
            uint width,
            uint rows,
            byte threshold,
            out NativePackedBitPlane outPlane);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_halftone_unpack_bits_msb(
            ref NativePackedBitPlane plane,
            uint width,
            byte[] outChannel,
            UIntPtr outSize);

        // Print Compression Codecs (4)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_codec_t82_encode_band(
            byte[] packedBits,
            UIntPtr packedLen,
            uint alignedWidth,
            uint rows,
            uint options,
            out NativeBuffer outBuf);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_codec_t82_decode_band(
            byte[] jbigPayload,
            UIntPtr jbigLen,
            uint alignedWidth,
            uint rows,
            uint options,
            byte[] outPacked,
            UIntPtr outSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_codec_lzo1x_compress(
            byte[] input,
            UIntPtr inputLen,
            out NativeBuffer outBuf);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_codec_lzo1x_decompress(
            byte[] input,
            UIntPtr inputLen,
            UIntPtr expectedLen,
            byte[] outBuf,
            UIntPtr outSize);

        // Sublimation Planes (5)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_sublim_encode_ymc(
            byte[] rgba,
            uint width,
            uint height,
            byte[] outY,
            byte[] outM,
            byte[] outC,
            UIntPtr planeSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_sublim_encode_k_plane(
            byte[] gray,
            uint width,
            uint height,
            out NativeBuffer outBuf);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_sublim_encode_o_plane(
            ref NativeRibbonPlaneSpec spec,
            out NativeBuffer outBuf);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_sublim_encode_s_plane(
            byte[] gray,
            UIntPtr grayLen,
            ref NativeRibbonPlaneSpec spec,
            out NativeBuffer outBuf);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_sublim_encode_w_plane(
            byte[] gray,
            UIntPtr grayLen,
            ref NativeRibbonPlaneSpec spec,
            out NativeBuffer outBuf);

        // Proprietary Thermal rgb2cmy (13)

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern void colorocket_thermal_options_init(ref NativeThermalOptions opt);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern void colorocket_thermal_options_init_ex(ref NativeThermalOptions opt, UIntPtr structSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern IntPtr colorocket_thermal_create(ref NativeThermalOptions opt);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_create_ex(
            ref NativeThermalOptions opt,
            IntPtr srcIcc,
            UIntPtr srcIccSize,
            IntPtr dstIcc,
            UIntPtr dstIccSize,
            out IntPtr engine);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_create_with_backend(
            ref NativeThermalOptions opt,
            IntPtr srcIcc,
            UIntPtr srcIccSize,
            IntPtr dstIcc,
            UIntPtr dstIccSize,
            int backend,
            out IntPtr engine);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern void colorocket_thermal_destroy(IntPtr engine);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern IntPtr colorocket_thermal_describe(IntPtr engine);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern IntPtr colorocket_thermal_notes(IntPtr engine);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_out_size(
            IntPtr engine,
            int inW,
            int inH,
            out int outW,
            out int outH);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_run(
            IntPtr engine,
            byte[] rgb,
            int w,
            int h,
            byte[] output,
            UIntPtr outSize,
            out int outW,
            out int outH);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_run_ex(
            IntPtr engine,
            byte[] pixels,
            int w,
            int h,
            UIntPtr stride,
            int pixelFormat,
            byte[] output,
            UIntPtr outSize,
            out int outW,
            out int outH);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_preview(
            IntPtr engine,
            byte[] planes,
            int w,
            int h,
            byte[] rgbOut,
            UIntPtr rgbOutSize,
            byte[] methodBuf,
            UIntPtr methodBufSize);

        [DllImport(LibName, CallingConvention = CallingConvention.Cdecl)]
        internal static extern int colorocket_thermal_convert(
            ref NativeThermalOptions opt,
            byte[] rgb,
            int w,
            int h,
            byte[] output,
            UIntPtr outSize,
            out int outW,
            out int outH);

        // Marshaling helpers

        internal static string PtrToUtf8(IntPtr ptr)
        {
            if (ptr == IntPtr.Zero)
                return string.Empty;
#if NET6_0_OR_GREATER
            return Marshal.PtrToStringUTF8(ptr) ?? string.Empty;
#else
            int len = 0;
            while (Marshal.ReadByte(ptr, len) != 0) len++;
            if (len == 0) return string.Empty;
            var buf = new byte[len];
            Marshal.Copy(ptr, buf, 0, len);
            return Encoding.UTF8.GetString(buf);
#endif
        }

        internal static unsafe string FixedBytesToUtf8(byte* ptr, int maxLen)
        {
            int len = 0;
            while (len < maxLen && ptr[len] != 0) len++;
            if (len == 0) return string.Empty;
            var buf = new byte[len];
            Marshal.Copy((IntPtr)ptr, buf, 0, len);
            return Encoding.UTF8.GetString(buf);
        }

        internal static string NullTerminatedUtf8(byte[] buf)
        {
            int len = Array.IndexOf(buf, (byte)0);
            if (len < 0) len = buf.Length;
            return len == 0 ? string.Empty : Encoding.UTF8.GetString(buf, 0, len);
        }

        internal static IntPtr AllocUtf8(string s)
        {
            if (s == null) return IntPtr.Zero;
            var bytes = Encoding.UTF8.GetBytes(s);
            var ptr = Marshal.AllocHGlobal(bytes.Length + 1);
            Marshal.Copy(bytes, 0, ptr, bytes.Length);
            Marshal.WriteByte(ptr, bytes.Length, 0);
            return ptr;
        }

        internal static byte[] CopyAndFreeBuffer(ref NativeBuffer buf)
        {
            try
            {
                int len = checked((int)buf.Len.ToUInt64());
                if (buf.Data == IntPtr.Zero || len == 0)
                    return new byte[0];
                var managed = new byte[len];
                Marshal.Copy(buf.Data, managed, 0, len);
                return managed;
            }
            finally
            {
                colorocket_buffer_free(ref buf);
            }
        }

        internal static void ThrowIfError(int rc)
        {
            if (rc != Ok)
            {
                throw new ColorocketException(rc, PtrToUtf8(colorocket_last_error()));
            }
        }
    }

    // MARK: - Managed Data Models

    public sealed class ProfileInfo
    {
        public string Colorspace { get; }
        public string DeviceClass { get; }
        public string Pcs { get; }
        public string Description { get; }
        public uint Channels { get; }

        public ProfileInfo(string colorspace, string deviceClass, string pcs, string description, uint channels)
        {
            Colorspace = colorspace;
            DeviceClass = deviceClass;
            Pcs = pcs;
            Description = description;
            Channels = channels;
        }
    }

    public sealed class PreviewImage
    {
        public byte[] Rgb { get; }
        public int Width { get; }
        public int Height { get; }
        public string Method { get; }

        public PreviewImage(byte[] rgb, int width, int height, string method)
        {
            Rgb = rgb;
            Width = width;
            Height = height;
            Method = method;
        }
    }

    public sealed class CmykPlanes
    {
        public byte[] C { get; }
        public byte[] M { get; }
        public byte[] Y { get; }
        public byte[] K { get; }
        public int Width { get; }
        public int Height { get; }

        public CmykPlanes(byte[] c, byte[] m, byte[] y, byte[] k, int width, int height)
        {
            C = c;
            M = m;
            Y = y;
            K = k;
            Width = width;
            Height = height;
        }
    }

    public sealed class CmyPlanes
    {
        public byte[] C { get; }
        public byte[] M { get; }
        public byte[] Y { get; }
        public int Width { get; }
        public int Height { get; }

        public CmyPlanes(byte[] c, byte[] m, byte[] y, int width, int height)
        {
            C = c;
            M = m;
            Y = y;
            Width = width;
            Height = height;
        }
    }

    public sealed class YmcPlanes
    {
        public byte[] Y { get; }
        public byte[] M { get; }
        public byte[] C { get; }
        public int Width { get; }
        public int Height { get; }

        public YmcPlanes(byte[] y, byte[] m, byte[] c, int width, int height)
        {
            Y = y;
            M = m;
            C = c;
            Width = width;
            Height = height;
        }
    }

    public sealed class PackedBitPlane
    {
        public byte[] PackedBits { get; }
        public uint AlignedWidth { get; }
        public uint Stride { get; }
        public uint Rows { get; }
        public uint DotCount { get; }

        public PackedBitPlane(byte[] packedBits, uint alignedWidth, uint stride, uint rows, uint dotCount = 0)
        {
            PackedBits = packedBits;
            AlignedWidth = alignedWidth;
            Stride = stride;
            Rows = rows;
            DotCount = dotCount;
        }
    }

    public sealed class CanvasRect
    {
        public int X { get; }
        public int Y { get; }
        public int Width { get; }
        public int Height { get; }

        public CanvasRect(int x, int y, int width, int height)
        {
            X = x;
            Y = y;
            Width = width;
            Height = height;
        }
    }

    public sealed class CanvasGeometryRequest
    {
        public double PaperWidthMm { get; set; }
        public double PaperHeightMm { get; set; }
        public int DpiX { get; set; }
        public int DpiY { get; set; }
        public bool Borderless { get; set; }
        public int Nup { get; set; } = 1;
        public int SrcWidth { get; set; }
        public int SrcHeight { get; set; }
        public bool RoundPageDims { get; set; }
    }

    public sealed class CanvasGeometry
    {
        public int PageWidthPx { get; }
        public int PageHeightPx { get; }
        public int AlignedWidthPx { get; }
        public int CanvasWidthPx { get; }
        public int CanvasHeightPx { get; }
        public int NupCols { get; }
        public int NupRows { get; }
        public int NupSlots { get; }
        public CanvasRect PrintableRect { get; }
        public IReadOnlyList<CanvasRect> SlotRects { get; }
        public bool RotateSource { get; }

        public CanvasGeometry(
            int pageWidthPx,
            int pageHeightPx,
            int alignedWidthPx,
            int canvasWidthPx,
            int canvasHeightPx,
            int nupCols,
            int nupRows,
            int nupSlots,
            CanvasRect printableRect,
            IReadOnlyList<CanvasRect> slotRects,
            bool rotateSource)
        {
            PageWidthPx = pageWidthPx;
            PageHeightPx = pageHeightPx;
            AlignedWidthPx = alignedWidthPx;
            CanvasWidthPx = canvasWidthPx;
            CanvasHeightPx = canvasHeightPx;
            NupCols = nupCols;
            NupRows = nupRows;
            NupSlots = nupSlots;
            PrintableRect = printableRect;
            SlotRects = slotRects;
            RotateSource = rotateSource;
        }
    }

    public sealed class RibbonPlaneSpec
    {
        public int PrintSide { get; set; }
        public uint Width { get; set; }
        public uint Height { get; set; }
        public int RibbonType { get; set; }
        public int PrintMode { get; set; }
        public int HalfOffset { get; set; }

        internal NativeRibbonPlaneSpec ToNative() => new NativeRibbonPlaneSpec
        {
            PrintSide = PrintSide,
            Width = Width,
            Height = Height,
            RibbonType = RibbonType,
            PrintMode = PrintMode,
            HalfOffset = HalfOffset,
        };
    }

    public sealed class ThermalOutput
    {
        public byte[] Planes { get; }
        public int Width { get; }
        public int Height { get; }
        public string Notes { get; }

        public int PlaneSize => Width * Height;

        public ThermalOutput(byte[] planes, int width, int height, string notes)
        {
            Planes = planes;
            Width = width;
            Height = height;
            Notes = notes;
        }
    }

    public sealed class ThermalOptions
    {
        public int? FrameWidth { get; set; }
        public int? FrameHeight { get; set; }
        public bool? FitEnabled { get; set; }
        public FitBasis? FitBasis { get; set; }
        public bool? RotateLandscape { get; set; }
        public byte[] PaperRgb { get; set; }

        public bool? SharpenEnabled { get; set; }
        public int? SharpenRadius { get; set; }
        public int? SharpenThreshold { get; set; }
        public double? SharpenAmount { get; set; }
        public double? SharpenSigma { get; set; }

        public string SrcProfile { get; set; }
        public string DstProfile { get; set; }
        public IccIntent? Intent { get; set; }
        public bool? BlackPointCompensation { get; set; }
        public bool? NoPrecalc { get; set; }
        public BlackMode? BlackMode { get; set; }
        public double[] BlackWeight { get; set; }

        public bool? LutEnabled { get; set; }
        public int[] ChannelOrder { get; set; }
        public string LutFile { get; set; }

        public NativeThermal[] Thermal { get; set; }

        internal unsafe NativeThermalOptions ToNative(out IntPtr srcPtr, out IntPtr dstPtr, out IntPtr lutPtr)
        {
            var raw = default(NativeThermalOptions);
            NativeMethods.colorocket_thermal_options_init_ex(ref raw, (UIntPtr)sizeof(NativeThermalOptions));
            srcPtr = IntPtr.Zero;
            dstPtr = IntPtr.Zero;
            lutPtr = IntPtr.Zero;

            if (FrameWidth.HasValue) raw.FrameWidth = FrameWidth.Value;
            if (FrameHeight.HasValue) raw.FrameHeight = FrameHeight.Value;
            if (FitEnabled.HasValue) raw.FitEnabled = FitEnabled.Value ? 1 : 0;
            if (FitBasis.HasValue) raw.FitBasis = (int)FitBasis.Value;
            if (RotateLandscape.HasValue) raw.RotateLandscape = RotateLandscape.Value ? 1 : 0;
            if (PaperRgb != null && PaperRgb.Length == 3)
            {
                raw.PaperRgb[0] = PaperRgb[0];
                raw.PaperRgb[1] = PaperRgb[1];
                raw.PaperRgb[2] = PaperRgb[2];
            }

            if (SharpenEnabled.HasValue) raw.SharpenEnabled = SharpenEnabled.Value ? 1 : 0;
            if (SharpenRadius.HasValue) raw.SharpenRadius = SharpenRadius.Value;
            if (SharpenThreshold.HasValue) raw.SharpenThreshold = SharpenThreshold.Value;
            if (SharpenAmount.HasValue) raw.SharpenAmount = SharpenAmount.Value;
            if (SharpenSigma.HasValue) raw.SharpenSigma = SharpenSigma.Value;

            if (SrcProfile != null)
            {
                srcPtr = NativeMethods.AllocUtf8(SrcProfile);
                raw.SrcProfile = srcPtr;
            }
            if (DstProfile != null)
            {
                dstPtr = NativeMethods.AllocUtf8(DstProfile);
                raw.DstProfile = dstPtr;
            }
            if (Intent.HasValue) raw.Intent = (int)Intent.Value;
            if (BlackPointCompensation.HasValue) raw.BlackPointCompensation = BlackPointCompensation.Value ? 1 : 0;
            if (NoPrecalc.HasValue) raw.NoPrecalc = NoPrecalc.Value ? 1 : 0;
            if (BlackMode.HasValue) raw.BlackMode = (int)BlackMode.Value;
            if (BlackWeight != null && BlackWeight.Length == 3)
            {
                raw.BlackWeight[0] = BlackWeight[0];
                raw.BlackWeight[1] = BlackWeight[1];
                raw.BlackWeight[2] = BlackWeight[2];
            }

            if (LutEnabled.HasValue) raw.LutEnabled = LutEnabled.Value ? 1 : 0;
            if (ChannelOrder != null && ChannelOrder.Length == 3)
            {
                raw.ChannelOrder[0] = ChannelOrder[0];
                raw.ChannelOrder[1] = ChannelOrder[1];
                raw.ChannelOrder[2] = ChannelOrder[2];
            }
            if (LutFile != null)
            {
                lutPtr = NativeMethods.AllocUtf8(LutFile);
                raw.LutFile = lutPtr;
            }

            if (Thermal != null && Thermal.Length == 3)
            {
                raw.Thermal0 = Thermal[0];
                raw.Thermal1 = Thermal[1];
                raw.Thermal2 = Thermal[2];
            }

            return raw;
        }
    }

    // MARK: - Registry & Loader Configuration

    public sealed class ColorocketConfig
    {
        public string Version { get; set; } = ColorocketRegistry.DefaultVersion;
        public string Variant { get; set; } = ColorocketRegistry.DefaultVariant;
        public string Registry { get; set; }
        public string LibraryPath { get; set; }
    }

    public static class ColorocketRegistry
    {
        public const string DefaultRegistry = "https://github.com/prtmax/colorocket/releases/download";
        public const string DefaultNativeVersion = "2.0.3";
        public const string DefaultVersion = DefaultNativeVersion;
        public const string DefaultVariant = "moxcms";

        public static string Resolve(string registry = null)
        {
            var baseUrl = string.IsNullOrWhiteSpace(registry)
                ? Environment.GetEnvironmentVariable("COLOROCKET_REGISTRY")
                : registry;
            if (string.IsNullOrWhiteSpace(baseUrl))
                baseUrl = DefaultRegistry;
            return baseUrl.TrimEnd('/');
        }

        public static string ResolveVariant(string variant = null)
        {
            var v = string.IsNullOrWhiteSpace(variant)
                ? Environment.GetEnvironmentVariable("COLOROCKET_VARIANT")
                : variant;
            v = string.IsNullOrWhiteSpace(v) ? DefaultVariant : v.Trim().ToLowerInvariant();
            if (v != "moxcms" && v != "lcms2" && v != "dual")
                throw new ArgumentException($"Unsupported COLOROCKET_VARIANT '{v}'. Expected moxcms, lcms2, or dual.", nameof(variant));
            return v;
        }

        public static string ResolveVersion(string version = null)
        {
            var v = string.IsNullOrWhiteSpace(version)
                ? Environment.GetEnvironmentVariable("COLOROCKET_NATIVE_VERSION")
                : version;
            v = string.IsNullOrWhiteSpace(v) ? DefaultNativeVersion : v.Trim();
            return v.StartsWith("v", StringComparison.OrdinalIgnoreCase) ? v.Substring(1) : v;
        }

        public static string ArtifactUrl(
            string version,
            string platform,
            string arch,
            string variant = null,
            string registry = null)
        {
            var ver = ResolveVersion(version);
            var resolvedVariant = ResolveVariant(variant);
            var ext = platform.Equals("windows", StringComparison.OrdinalIgnoreCase) ? "zip" : "tar.gz";
            return $"{Resolve(registry)}/v{ver}/colorocket-v{ver}-{platform}-{arch}-{resolvedVariant}.{ext}";
        }
    }

    // MARK: - Unified Root Handle (`Colorocket`)

    public sealed class Colorocket
    {
        private static readonly object ResolverLock = new object();
        private static string _configuredLibraryPath;
#if NET6_0_OR_GREATER
        private static bool _resolverInstalled;
#else
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr LoadLibrary(string lpFileName);
#endif

        public ColorocketConfig Config { get; }
        public ColorNamespace Color { get; } = new ColorNamespace();
        public ImageNamespace Image { get; } = new ImageNamespace();
        public HalftoneNamespace Halftone { get; } = new HalftoneNamespace();
        public CodecNamespace Codec { get; } = new CodecNamespace();
        public SublimationNamespace Sublimation { get; } = new SublimationNamespace();
        public ThermalNamespace Thermal { get; } = new ThermalNamespace();

        private Colorocket(ColorocketConfig config)
        {
            Config = config;
        }

        public static Colorocket Open(ColorocketConfig config = null)
        {
            var cfg = config ?? new ColorocketConfig();
            ConfigureNativeResolver(cfg);
            return new Colorocket(cfg);
        }

        private static void ConfigureNativeResolver(ColorocketConfig cfg)
        {
            lock (ResolverLock)
            {
                if (!string.IsNullOrWhiteSpace(cfg.LibraryPath))
                {
                    _configuredLibraryPath = cfg.LibraryPath;
                }
#if NET6_0_OR_GREATER
                if (!_resolverInstalled)
                {
                    NativeLibrary.SetDllImportResolver(typeof(Colorocket).Assembly, ResolveNativeLibrary);
                    _resolverInstalled = true;
                }
#else
                var explicitPath = _configuredLibraryPath
                    ?? Environment.GetEnvironmentVariable("COLOROCKET_LIB_PATH");
                if (!string.IsNullOrWhiteSpace(explicitPath)
                    && File.Exists(explicitPath)
                    && Environment.OSVersion.Platform == PlatformID.Win32NT)
                {
                    LoadLibrary(explicitPath);
                }
#endif
            }
        }

#if NET6_0_OR_GREATER
        private static IntPtr ResolveNativeLibrary(string libraryName, Assembly assembly, DllImportSearchPath? searchPath)
        {
            if (!string.Equals(libraryName, NativeMethods.LibName, StringComparison.Ordinal))
                return IntPtr.Zero;

            var explicitPath = _configuredLibraryPath
                ?? Environment.GetEnvironmentVariable("COLOROCKET_LIB_PATH");
            if (!string.IsNullOrWhiteSpace(explicitPath) && File.Exists(explicitPath))
            {
                if (NativeLibrary.TryLoad(explicitPath, out var explicitHandle))
                    return explicitHandle;
            }

            if (NativeLibrary.TryLoad(libraryName, assembly, searchPath, out var defaultHandle))
                return defaultHandle;

            return IntPtr.Zero;
        }
#endif

        public string Version => NativeMethods.PtrToUtf8(NativeMethods.colorocket_version());
        public string LastError => NativeMethods.PtrToUtf8(NativeMethods.colorocket_last_error());
        public int LastErrorCode => NativeMethods.colorocket_last_error_code();

        public string ModuleDir()
        {
            var buf = new byte[4096];
            int rc = NativeMethods.colorocket_module_dir(buf, buf.Length);
            NativeMethods.ThrowIfError(rc);
            return NativeMethods.NullTerminatedUtf8(buf);
        }
    }

    // MARK: - 1. Color Namespace (`colorocket_icc_*`)

    public sealed class ColorNamespace
    {
        public unsafe ProfileInfo ProbeProfile(byte[] iccData, IccBackend backend = IccBackend.Default)
        {
            int rc = NativeMethods.colorocket_icc_probe(iccData, (UIntPtr)iccData.Length, (int)backend, out var raw);
            NativeMethods.ThrowIfError(rc);
            return new ProfileInfo(
                NativeMethods.FixedBytesToUtf8(raw.Colorspace, 16),
                NativeMethods.FixedBytesToUtf8(raw.DeviceClass, 16),
                NativeMethods.FixedBytesToUtf8(raw.Pcs, 16),
                NativeMethods.FixedBytesToUtf8(raw.Description, 256),
                raw.Channels);
        }

        public byte[] IccTransformRgba(
            byte[] srcIcc,
            byte[] dstIcc,
            byte[] rgbaIn,
            uint width,
            uint height,
            IccIntent intent = IccIntent.Perceptual,
            bool bpc = true,
            IccBackend backend = IccBackend.Default)
        {
            var output = new byte[checked((int)width * (int)height * 4)];
            int rc = NativeMethods.colorocket_icc_transform_rgba(
                srcIcc,
                (UIntPtr)(srcIcc?.Length ?? 0),
                dstIcc,
                (UIntPtr)dstIcc.Length,
                rgbaIn,
                width,
                height,
                (int)intent,
                bpc ? 1 : 0,
                (int)backend,
                output,
                (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public PreviewImage CmyToSrgbPreview(
            byte[] dstIcc,
            byte[] c,
            byte[] m,
            byte[] y,
            uint width,
            uint height,
            IccBackend backend = IccBackend.Default)
        {
            var rgbOut = new byte[checked((int)width * (int)height * 3)];
            var methodBuf = new byte[64];
            int rc = NativeMethods.colorocket_icc_cmy_to_srgb_preview(
                dstIcc,
                (UIntPtr)(dstIcc?.Length ?? 0),
                c,
                m,
                y,
                width,
                height,
                (int)backend,
                rgbOut,
                (UIntPtr)rgbOut.Length,
                methodBuf,
                (UIntPtr)methodBuf.Length);
            NativeMethods.ThrowIfError(rc);
            return new PreviewImage(rgbOut, (int)width, (int)height, NativeMethods.NullTerminatedUtf8(methodBuf));
        }
    }

    // MARK: - 2. Image Namespace (`colorocket_img_*`)

    public sealed class ImageNamespace
    {
        public byte[] RgbaToRgbWhite(byte[] rgbaIn, int pixelCount)
        {
            var output = new byte[checked(pixelCount * 3)];
            int rc = NativeMethods.colorocket_img_rgba_to_rgb_white(
                rgbaIn,
                (UIntPtr)pixelCount,
                output,
                (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public CmykPlanes RgbToCmykPlanes(byte[] rgbIn, uint width, uint height)
        {
            int planeSize = checked((int)width * (int)height);
            var c = new byte[planeSize];
            var m = new byte[planeSize];
            var y = new byte[planeSize];
            var k = new byte[planeSize];
            int rc = NativeMethods.colorocket_img_rgb_to_cmyk_planes(
                rgbIn, width, height, c, m, y, k, (UIntPtr)planeSize);
            NativeMethods.ThrowIfError(rc);
            return new CmykPlanes(c, m, y, k, (int)width, (int)height);
        }

        public CmyPlanes RgbToCmyPlanes(byte[] rgbIn, uint width, uint height)
        {
            int planeSize = checked((int)width * (int)height);
            var c = new byte[planeSize];
            var m = new byte[planeSize];
            var y = new byte[planeSize];
            int rc = NativeMethods.colorocket_img_rgb_to_cmy_planes(
                rgbIn, width, height, c, m, y, (UIntPtr)planeSize);
            NativeMethods.ThrowIfError(rc);
            return new CmyPlanes(c, m, y, (int)width, (int)height);
        }

        public byte[] RgbToMonoDarkness(byte[] rgbIn, uint width, uint height)
        {
            var output = new byte[checked((int)width * (int)height)];
            int rc = NativeMethods.colorocket_img_rgb_to_mono_darkness(
                rgbIn, width, height, output, (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public byte[] VerticalLineBeautify(byte[] rgbaIn, uint width, uint height)
        {
            var output = new byte[checked((int)width * (int)height * 4)];
            int rc = NativeMethods.colorocket_img_vertical_line_beautify(
                rgbaIn, width, height, output, (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public unsafe CanvasGeometry ComputeCanvasGeometry(CanvasGeometryRequest request)
        {
            var rawReq = new NativeCanvasGeometryRequest
            {
                PaperWidthMm = request.PaperWidthMm,
                PaperHeightMm = request.PaperHeightMm,
                DpiX = request.DpiX,
                DpiY = request.DpiY,
                Borderless = request.Borderless ? 1 : 0,
                Nup = request.Nup,
                SrcWidth = request.SrcWidth,
                SrcHeight = request.SrcHeight,
                RoundPageDims = request.RoundPageDims ? 1 : 0,
            };
            int rc = NativeMethods.colorocket_img_canvas_geometry(ref rawReq, out var raw);
            NativeMethods.ThrowIfError(rc);

            int count = (int)Math.Min(raw.SlotCount, (uint)NativeMethods.MaxNupSlots);
            var slots = new CanvasRect[count];
            for (int i = 0; i < count; i++)
            {
                int off = i * 4;
                slots[i] = new CanvasRect(
                    raw.SlotRects[off],
                    raw.SlotRects[off + 1],
                    raw.SlotRects[off + 2],
                    raw.SlotRects[off + 3]);
            }

            return new CanvasGeometry(
                raw.PageWidthPx,
                raw.PageHeightPx,
                raw.AlignedWidthPx,
                raw.CanvasWidthPx,
                raw.CanvasHeightPx,
                raw.NupCols,
                raw.NupRows,
                raw.NupSlots,
                new CanvasRect(
                    raw.PrintableRect.X,
                    raw.PrintableRect.Y,
                    raw.PrintableRect.Width,
                    raw.PrintableRect.Height),
                slots,
                raw.RotateSource != 0);
        }

        public int ExifOrientation(byte[] data)
        {
            int rc = NativeMethods.colorocket_img_exif_orientation(data, (UIntPtr)data.Length, out int orientation);
            NativeMethods.ThrowIfError(rc);
            return orientation;
        }

        public (byte[] Rgb, int Width, int Height) ApplyOrientation(byte[] rgb, int width, int height, int orientation)
        {
            var output = new byte[checked(width * height * 3)];
            int rc = NativeMethods.colorocket_img_apply_orientation(
                rgb, width, height, orientation, output, (UIntPtr)output.Length, out int ow, out int oh);
            NativeMethods.ThrowIfError(rc);
            return (output, ow, oh);
        }
    }

    // MARK: - 3. Halftone Namespace (`colorocket_halftone_*`)

    public sealed class HalftoneNamespace
    {
        public byte[] Dither(
            DitherAlgorithm algo,
            byte[] bufIn,
            uint width,
            uint height,
            byte channels,
            byte threshold = 128)
        {
            var output = new byte[checked((int)width * (int)height * channels)];
            int rc = NativeMethods.colorocket_halftone_dither(
                (int)algo, bufIn, width, height, channels, threshold, output, (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public byte[] DitherStrip(
            DitherAlgorithm algo,
            byte[] bufIn,
            uint width,
            uint rows,
            bool hasNextRow,
            byte channels,
            byte threshold = 128,
            uint rowOffset = 0,
            int[] carryErrRow = null)
        {
            int totalRows = checked((int)rows + (hasNextRow ? 1 : 0));
            var output = new byte[checked(totalRows * (int)width * channels)];
            int rc = NativeMethods.colorocket_halftone_dither_strip(
                (int)algo,
                bufIn,
                width,
                rows,
                hasNextRow ? 1 : 0,
                channels,
                threshold,
                rowOffset,
                carryErrRow,
                (UIntPtr)(carryErrRow?.Length ?? 0),
                output,
                (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public PackedBitPlane PackBitsMsb(byte[] channelIn, uint width, uint rows, byte threshold = 128)
        {
            int rc = NativeMethods.colorocket_halftone_pack_bits_msb(channelIn, width, rows, threshold, out var raw);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref raw.PackedBits);
                NativeMethods.ThrowIfError(rc);
            }
            var packed = NativeMethods.CopyAndFreeBuffer(ref raw.PackedBits);
            return new PackedBitPlane(packed, raw.AlignedWidth, raw.Stride, raw.Rows, raw.DotCount);
        }

        public byte[] UnpackBitsMsb(PackedBitPlane plane, uint width)
        {
            var output = new byte[checked((int)width * (int)plane.Rows)];
            var pin = GCHandle.Alloc(plane.PackedBits, GCHandleType.Pinned);
            try
            {
                var raw = new NativePackedBitPlane
                {
                    PackedBits = new NativeBuffer
                    {
                        Data = pin.AddrOfPinnedObject(),
                        Len = (UIntPtr)plane.PackedBits.Length,
                    },
                    AlignedWidth = plane.AlignedWidth,
                    Stride = plane.Stride,
                    Rows = plane.Rows,
                    DotCount = plane.DotCount,
                };
                int rc = NativeMethods.colorocket_halftone_unpack_bits_msb(ref raw, width, output, (UIntPtr)output.Length);
                NativeMethods.ThrowIfError(rc);
                return output;
            }
            finally
            {
                pin.Free();
            }
        }
    }

    // MARK: - 4. Codec Namespace (`colorocket_codec_*`)

    public sealed class CodecNamespace
    {
        public byte[] T82EncodeBand(
            byte[] packedBits,
            uint alignedWidth,
            uint rows,
            T82Options options = T82Options.Default)
        {
            int rc = NativeMethods.colorocket_codec_t82_encode_band(
                packedBits, (UIntPtr)packedBits.Length, alignedWidth, rows, (uint)options, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }

        public byte[] T82DecodeBand(
            byte[] jbigPayload,
            uint alignedWidth,
            uint rows,
            T82Options options = T82Options.Default)
        {
            var output = new byte[checked((int)(alignedWidth / 8) * (int)rows)];
            int rc = NativeMethods.colorocket_codec_t82_decode_band(
                jbigPayload,
                (UIntPtr)jbigPayload.Length,
                alignedWidth,
                rows,
                (uint)options,
                output,
                (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }

        public byte[] Lzo1xCompress(byte[] input)
        {
            int rc = NativeMethods.colorocket_codec_lzo1x_compress(input, (UIntPtr)input.Length, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }

        public byte[] Lzo1xDecompress(byte[] input, int expectedLen)
        {
            var output = new byte[expectedLen];
            int rc = NativeMethods.colorocket_codec_lzo1x_decompress(
                input, (UIntPtr)input.Length, (UIntPtr)expectedLen, output, (UIntPtr)output.Length);
            NativeMethods.ThrowIfError(rc);
            return output;
        }
    }

    // MARK: - 5. Sublimation Namespace (`colorocket_sublim_*`)

    public sealed class SublimationNamespace
    {
        public YmcPlanes EncodeYmc(byte[] rgba, uint width, uint height)
        {
            int planeSize = checked((int)width * (int)height);
            var y = new byte[planeSize];
            var m = new byte[planeSize];
            var c = new byte[planeSize];
            int rc = NativeMethods.colorocket_sublim_encode_ymc(
                rgba, width, height, y, m, c, (UIntPtr)planeSize);
            NativeMethods.ThrowIfError(rc);
            return new YmcPlanes(y, m, c, (int)width, (int)height);
        }

        public byte[] EncodeKPlane(byte[] gray, uint width, uint height)
        {
            int rc = NativeMethods.colorocket_sublim_encode_k_plane(gray, width, height, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }

        public byte[] EncodeOPlane(RibbonPlaneSpec spec)
        {
            var rawSpec = spec.ToNative();
            int rc = NativeMethods.colorocket_sublim_encode_o_plane(ref rawSpec, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }

        public byte[] EncodeSPlane(byte[] gray, RibbonPlaneSpec spec)
        {
            var rawSpec = spec.ToNative();
            int rc = NativeMethods.colorocket_sublim_encode_s_plane(
                gray, (UIntPtr)gray.Length, ref rawSpec, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }

        public byte[] EncodeWPlane(byte[] gray, RibbonPlaneSpec spec)
        {
            var rawSpec = spec.ToNative();
            int rc = NativeMethods.colorocket_sublim_encode_w_plane(
                gray, (UIntPtr)gray.Length, ref rawSpec, out var outBuf);
            if (rc != NativeMethods.Ok)
            {
                NativeMethods.colorocket_buffer_free(ref outBuf);
                NativeMethods.ThrowIfError(rc);
            }
            return NativeMethods.CopyAndFreeBuffer(ref outBuf);
        }
    }

    // MARK: - 6. Thermal Namespace (`colorocket_thermal_*`)

    public sealed class ThermalNamespace
    {
        public ColorocketThermalEngine CreateEngine(
            ThermalOptions options = null,
            byte[] srcIcc = null,
            byte[] dstIcc = null,
            IccBackend backend = IccBackend.Default)
        {
            return new ColorocketThermalEngine(options, srcIcc, dstIcc, backend);
        }

        public ThermalOutput Convert(ThermalOptions options, byte[] rgb, int width, int height)
        {
            var opts = options ?? new ThermalOptions();
            var raw = opts.ToNative(out var srcStr, out var dstStr, out var lutStr);
            try
            {
                int guessW = raw.FitEnabled != 0 ? raw.FrameWidth : width;
                int guessH = raw.FitEnabled != 0 ? raw.FrameHeight : height;
                int cap = Math.Max(checked(guessW * guessH), checked(width * height)) * 3;
                var output = new byte[cap];
                int rc = NativeMethods.colorocket_thermal_convert(
                    ref raw, rgb, width, height, output, (UIntPtr)output.Length, out int aw, out int ah);
                NativeMethods.ThrowIfError(rc);
                int exact = checked(aw * ah * 3);
                if (output.Length != exact)
                {
                    Array.Resize(ref output, exact);
                }
                return new ThermalOutput(output, aw, ah, string.Empty);
            }
            finally
            {
                if (srcStr != IntPtr.Zero) Marshal.FreeHGlobal(srcStr);
                if (dstStr != IntPtr.Zero) Marshal.FreeHGlobal(dstStr);
                if (lutStr != IntPtr.Zero) Marshal.FreeHGlobal(lutStr);
            }
        }
    }

    public sealed class ColorocketThermalEngine : IDisposable
    {
        private IntPtr _handle;

        public ColorocketThermalEngine(
            ThermalOptions options = null,
            byte[] srcIcc = null,
            byte[] dstIcc = null,
            IccBackend backend = IccBackend.Default)
        {
            var opts = options ?? new ThermalOptions();
            var raw = opts.ToNative(out var srcStr, out var dstStr, out var lutStr);
            GCHandle srcPin = default;
            GCHandle dstPin = default;
            try
            {
                IntPtr srcPtr = IntPtr.Zero;
                IntPtr dstPtr = IntPtr.Zero;
                if (srcIcc != null && srcIcc.Length > 0)
                {
                    srcPin = GCHandle.Alloc(srcIcc, GCHandleType.Pinned);
                    srcPtr = srcPin.AddrOfPinnedObject();
                }
                if (dstIcc != null && dstIcc.Length > 0)
                {
                    dstPin = GCHandle.Alloc(dstIcc, GCHandleType.Pinned);
                    dstPtr = dstPin.AddrOfPinnedObject();
                }

                int rc;
                if (backend == IccBackend.Default && srcPtr == IntPtr.Zero && dstPtr == IntPtr.Zero)
                {
                    _handle = NativeMethods.colorocket_thermal_create(ref raw);
                    rc = _handle != IntPtr.Zero ? NativeMethods.Ok : NativeMethods.colorocket_last_error_code();
                }
                else if (backend == IccBackend.Default)
                {
                    rc = NativeMethods.colorocket_thermal_create_ex(
                        ref raw,
                        srcPtr,
                        (UIntPtr)(srcIcc?.Length ?? 0),
                        dstPtr,
                        (UIntPtr)(dstIcc?.Length ?? 0),
                        out _handle);
                }
                else
                {
                    rc = NativeMethods.colorocket_thermal_create_with_backend(
                        ref raw,
                        srcPtr,
                        (UIntPtr)(srcIcc?.Length ?? 0),
                        dstPtr,
                        (UIntPtr)(dstIcc?.Length ?? 0),
                        (int)backend,
                        out _handle);
                }
                NativeMethods.ThrowIfError(rc);
            }
            finally
            {
                if (srcPin.IsAllocated) srcPin.Free();
                if (dstPin.IsAllocated) dstPin.Free();
                if (srcStr != IntPtr.Zero) Marshal.FreeHGlobal(srcStr);
                if (dstStr != IntPtr.Zero) Marshal.FreeHGlobal(dstStr);
                if (lutStr != IntPtr.Zero) Marshal.FreeHGlobal(lutStr);
            }
        }

        public string Describe => _handle == IntPtr.Zero
            ? string.Empty
            : NativeMethods.PtrToUtf8(NativeMethods.colorocket_thermal_describe(_handle));

        public string Notes => _handle == IntPtr.Zero
            ? string.Empty
            : NativeMethods.PtrToUtf8(NativeMethods.colorocket_thermal_notes(_handle));

        public (int Width, int Height) OutSize(int inWidth, int inHeight)
        {
            EnsureOpen();
            int rc = NativeMethods.colorocket_thermal_out_size(_handle, inWidth, inHeight, out int w, out int h);
            NativeMethods.ThrowIfError(rc);
            return (w, h);
        }

        public ThermalOutput Run(byte[] rgb, int width, int height)
        {
            EnsureOpen();
            var (ow, oh) = OutSize(width, height);
            var output = new byte[checked(ow * oh * 3)];
            int rc = NativeMethods.colorocket_thermal_run(
                _handle, rgb, width, height, output, (UIntPtr)output.Length, out int aw, out int ah);
            NativeMethods.ThrowIfError(rc);
            return new ThermalOutput(output, aw, ah, Notes);
        }

        public ThermalOutput RunEx(
            byte[] pixels,
            int width,
            int height,
            int stride = 0,
            PixelFormat format = PixelFormat.Rgb8)
        {
            EnsureOpen();
            var (ow, oh) = OutSize(width, height);
            var output = new byte[checked(ow * oh * 3)];
            int rc = NativeMethods.colorocket_thermal_run_ex(
                _handle, pixels, width, height, (UIntPtr)stride, (int)format,
                output, (UIntPtr)output.Length, out int aw, out int ah);
            NativeMethods.ThrowIfError(rc);
            return new ThermalOutput(output, aw, ah, Notes);
        }

        public PreviewImage Preview(ThermalOutput output)
            => Preview(output.Planes, output.Width, output.Height);

        public PreviewImage Preview(byte[] planes, int width, int height)
        {
            EnsureOpen();
            var rgbOut = new byte[checked(width * height * 3)];
            var methodBuf = new byte[64];
            int rc = NativeMethods.colorocket_thermal_preview(
                _handle,
                planes,
                width,
                height,
                rgbOut,
                (UIntPtr)rgbOut.Length,
                methodBuf,
                (UIntPtr)methodBuf.Length);
            NativeMethods.ThrowIfError(rc);
            return new PreviewImage(rgbOut, width, height, NativeMethods.NullTerminatedUtf8(methodBuf));
        }

        private void EnsureOpen()
        {
            if (_handle == IntPtr.Zero)
                throw new ObjectDisposedException(nameof(ColorocketThermalEngine));
        }

        public void Dispose()
        {
            if (_handle != IntPtr.Zero)
            {
                NativeMethods.colorocket_thermal_destroy(_handle);
                _handle = IntPtr.Zero;
            }
            GC.SuppressFinalize(this);
        }

        ~ColorocketThermalEngine()
        {
            if (_handle != IntPtr.Zero)
            {
                NativeMethods.colorocket_thermal_destroy(_handle);
                _handle = IntPtr.Zero;
            }
        }
    }

    // MARK: - Blazor WebAssembly (JSImport) Bridge Interface

    /// <summary>
    /// Optional bridge interface for Blazor WebAssembly (<c>browser-wasm</c>) hosts.
    /// In browser environments where native P/Invoke (<c>libcolorocket</c>) is unavailable,
    /// load <c>colorocket_wasm.wasm</c> via JS interop (<c>[JSImport]</c> on .NET 7+ /
    /// <c>IJSInProcessRuntime</c>) and bind calls to the exported wasm-bindgen functions
    /// (<c>version</c>, <c>iccTransformRgba</c>, <c>rgbToCmykPlanes</c>, <c>dither</c>,
    /// <c>t82EncodeBand</c>, <c>lzo1xCompress</c>, <c>sublimationEncodeYmc</c>,
    /// <c>thermalConvertRgba</c>, etc.).
    /// </summary>
    public interface IColorocketWasmBridge
    {
        string Version();
        byte[] RgbaToRgbWhite(byte[] rgbaIn, int pixelCount);
        byte[] RgbToMonoDarkness(byte[] rgbIn, uint width, uint height);
        byte[] Dither(DitherAlgorithm algo, byte[] bufIn, uint width, uint height, byte channels, byte threshold = 128);
        byte[] Lzo1xCompress(byte[] input);
        byte[] Lzo1xDecompress(byte[] input, int expectedLen);
        string ComputeCanvasGeometryJson(string requestJson);
        byte[] ThermalConvertRgba(byte[] pixels, uint width, uint height, int stride, PixelFormat format, byte[] dstIcc, string optionsJson);
    }
}
