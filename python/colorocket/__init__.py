"""Python ctypes SDK for the `colorocket` v2.0 unified native C ABI (`libcolorocket`)."""

from __future__ import annotations

import ctypes
import ctypes.util
import os
from dataclasses import dataclass
from enum import IntEnum, IntFlag
from pathlib import Path
from typing import List, Optional, Sequence, Tuple, Union

from .resolver import (
    DEFAULT_REGISTRY,
    DEFAULT_VARIANT,
    DEFAULT_VERSION,
    VALID_VARIANTS,
    ColorocketResolver,
    default_cache_dir,
    ensure_library,
    platform_lib_names,
    resolve_registry,
)

__all__ = [
    "DEFAULT_REGISTRY",
    "DEFAULT_VERSION",
    "DEFAULT_VARIANT",
    "VALID_VARIANTS",
    "COLOROCKET_ABI_VERSION",
    "COLOROCKET_OK",
    "COLOROCKET_E_ARG",
    "COLOROCKET_E_BUFFER",
    "COLOROCKET_E_CONFIG",
    "COLOROCKET_E_RUN",
    "COLOROCKET_E_IO",
    "COLOROCKET_E_CODEC",
    "COLOROCKET_MAX_NUP_SLOTS",
    "ColorocketError",
    "ColorocketResolver",
    "PixelFormat",
    "IccBackend",
    "IccIntent",
    "RenderingIntent",
    "FitBasis",
    "BlackMode",
    "ThermalMode",
    "DitherAlgorithm",
    "T82Options",
    "ProfileInfo",
    "PreviewImage",
    "CmykPlanes",
    "CmyPlanes",
    "YmcPlanes",
    "PackedBitPlane",
    "CanvasRect",
    "CanvasGeometryRequest",
    "CanvasGeometry",
    "RibbonPlaneSpec",
    "ThermalConfig",
    "ThermalOptions",
    "ColorocketOptions",
    "ThermalResult",
    "ThermalEngine",
    "ColorocketEngine",
    "ColorNamespace",
    "ImageNamespace",
    "HalftoneNamespace",
    "CodecNamespace",
    "SublimationNamespace",
    "ThermalNamespace",
    "Colorocket",
    "default_cache_dir",
    "resolve_registry",
    "ensure_library",
    "load_library",
    "version",
]

COLOROCKET_ABI_VERSION = 2

COLOROCKET_OK = 0
COLOROCKET_E_ARG = 1
COLOROCKET_E_BUFFER = 2
COLOROCKET_E_CONFIG = 3
COLOROCKET_E_RUN = 4
COLOROCKET_E_IO = 5
COLOROCKET_E_CODEC = 6

COLOROCKET_MAX_NUP_SLOTS = 64


class PixelFormat(IntEnum):
    RGB8 = 0
    RGBA8 = 1
    BGRA8 = 2
    RGBX8 = 3


class IccBackend(IntEnum):
    DEFAULT = 0
    MOXCMS = 1
    LCMS2 = 2


class IccIntent(IntEnum):
    PERCEPTUAL = 0
    RELATIVE_COLORIMETRIC = 1
    SATURATION = 2
    ABSOLUTE_COLORIMETRIC = 3


RenderingIntent = IccIntent


class BlackMode(IntEnum):
    FOLD = 0
    DROP = 1


class FitBasis(IntEnum):
    HEIGHT = 0
    WIDTH = 1


class ThermalMode(IntEnum):
    ADDITIVE = 0
    RELATIVE = 1


class DitherAlgorithm(IntEnum):
    THRESHOLD = 0
    FLOYD_STEINBERG = 1
    VENDOR_RGB_LUT = 2
    VENDOR_MONO_SERPENTINE = 3
    BAYER8X8_INKJET = 4
    BAYER8X8_SUBLIMATION = 5
    TEXT_LINE_ENHANCE = 6


class T82Options(IntFlag):
    NONE = 0
    TPBON = 8
    LRLTWO = 64
    DEFAULT = 72


class ColorocketError(RuntimeError):
    """Error raised when a `colorocket_*` C API call returns a non-zero status."""

    def __init__(self, code: int, message: str) -> None:
        super().__init__(f"[colorocket error {code}] {message}")
        self.code = code
        self.message = message


# ---------------------------------------------------------------------------
# C ABI struct layouts (ABI v2)
# ---------------------------------------------------------------------------


class _CColorocketBuffer(ctypes.Structure):
    _fields_ = [
        ("data", ctypes.POINTER(ctypes.c_uint8)),
        ("len", ctypes.c_size_t),
    ]


class _CColorocketPackedBitPlane(ctypes.Structure):
    _fields_ = [
        ("packed_bits", _CColorocketBuffer),
        ("aligned_width", ctypes.c_uint32),
        ("stride", ctypes.c_uint32),
        ("rows", ctypes.c_uint32),
        ("dot_count", ctypes.c_uint32),
    ]


class _CColorocketProfileInfo(ctypes.Structure):
    _fields_ = [
        ("colorspace", ctypes.c_char * 16),
        ("device_class", ctypes.c_char * 16),
        ("pcs", ctypes.c_char * 16),
        ("description", ctypes.c_char * 256),
        ("channels", ctypes.c_uint32),
    ]


class _CColorocketCanvasGeometryRequest(ctypes.Structure):
    _fields_ = [
        ("paper_width_mm", ctypes.c_double),
        ("paper_height_mm", ctypes.c_double),
        ("dpi_x", ctypes.c_int32),
        ("dpi_y", ctypes.c_int32),
        ("borderless", ctypes.c_int32),
        ("nup", ctypes.c_int32),
        ("src_width", ctypes.c_int32),
        ("src_height", ctypes.c_int32),
        ("round_page_dims", ctypes.c_int32),
    ]


class _CColorocketCanvasRect(ctypes.Structure):
    _fields_ = [
        ("x", ctypes.c_int32),
        ("y", ctypes.c_int32),
        ("width", ctypes.c_int32),
        ("height", ctypes.c_int32),
    ]


class _CColorocketCanvasGeometry(ctypes.Structure):
    _fields_ = [
        ("page_width_px", ctypes.c_int32),
        ("page_height_px", ctypes.c_int32),
        ("aligned_width_px", ctypes.c_int32),
        ("canvas_width_px", ctypes.c_int32),
        ("canvas_height_px", ctypes.c_int32),
        ("nup_cols", ctypes.c_int32),
        ("nup_rows", ctypes.c_int32),
        ("nup_slots", ctypes.c_int32),
        ("printable_rect", _CColorocketCanvasRect),
        ("slot_count", ctypes.c_uint32),
        ("slot_rects", _CColorocketCanvasRect * COLOROCKET_MAX_NUP_SLOTS),
        ("rotate_source", ctypes.c_int32),
    ]


class _CColorocketRibbonPlaneSpec(ctypes.Structure):
    _fields_ = [
        ("print_side", ctypes.c_int32),
        ("width", ctypes.c_uint32),
        ("height", ctypes.c_uint32),
        ("ribbon_type", ctypes.c_int32),
        ("print_mode", ctypes.c_int32),
        ("half_offset", ctypes.c_int32),
    ]


class _CColorocketThermal(ctypes.Structure):
    _fields_ = [
        ("enabled", ctypes.c_int32),
        ("mode", ctypes.c_int32),
        ("weight", ctypes.c_double),
        ("keep_ratio", ctypes.c_double),
        ("up3", ctypes.c_double),
        ("up2", ctypes.c_double),
        ("up2s", ctypes.c_double),
        ("up1", ctypes.c_double),
        ("up1s", ctypes.c_double),
        ("cur", ctypes.c_double),
        ("dn", ctypes.c_double),
    ]


class _CColorocketThermalOptions(ctypes.Structure):
    _fields_ = [
        ("struct_size", ctypes.c_uint32),
        ("abi_version", ctypes.c_uint32),
        ("frame_width", ctypes.c_int32),
        ("frame_height", ctypes.c_int32),
        ("fit_enabled", ctypes.c_int32),
        ("fit_basis", ctypes.c_int32),
        ("rotate_landscape", ctypes.c_int32),
        ("paper_rgb", ctypes.c_uint8 * 3),
        ("_reserved0", ctypes.c_uint8),
        ("sharpen_enabled", ctypes.c_int32),
        ("sharpen_radius", ctypes.c_int32),
        ("sharpen_threshold", ctypes.c_int32),
        ("sharpen_amount", ctypes.c_double),
        ("sharpen_sigma", ctypes.c_double),
        ("src_profile", ctypes.c_char_p),
        ("dst_profile", ctypes.c_char_p),
        ("intent", ctypes.c_int32),
        ("black_point_compensation", ctypes.c_int32),
        ("no_precalc", ctypes.c_int32),
        ("black_mode", ctypes.c_int32),
        ("black_weight", ctypes.c_double * 3),
        ("lut_enabled", ctypes.c_int32),
        ("channel_order", ctypes.c_int32 * 3),
        ("lut_file", ctypes.c_char_p),
        ("thermal", _CColorocketThermal * 3),
    ]


# ---------------------------------------------------------------------------
# Dynamic library loading & C ABI signature binding (42 symbols)
# ---------------------------------------------------------------------------

_LIB: Optional[ctypes.CDLL] = None


def _configure_signatures(lib: ctypes.CDLL) -> ctypes.CDLL:
    c_void_p = ctypes.c_void_p
    c_char_p = ctypes.c_char_p
    c_int32 = ctypes.c_int32
    c_uint32 = ctypes.c_uint32
    c_uint8 = ctypes.c_uint8
    c_size_t = ctypes.c_size_t
    c_uint8_p = ctypes.POINTER(ctypes.c_uint8)
    c_int32_p = ctypes.POINTER(ctypes.c_int32)
    c_buf_p = ctypes.POINTER(_CColorocketBuffer)
    c_plane_p = ctypes.POINTER(_CColorocketPackedBitPlane)
    c_prof_p = ctypes.POINTER(_CColorocketProfileInfo)
    c_geom_req_p = ctypes.POINTER(_CColorocketCanvasGeometryRequest)
    c_geom_p = ctypes.POINTER(_CColorocketCanvasGeometry)
    c_ribbon_p = ctypes.POINTER(_CColorocketRibbonPlaneSpec)
    c_opt_p = ctypes.POINTER(_CColorocketThermalOptions)

    # Core / Memory (5)
    lib.colorocket_version.argtypes = []
    lib.colorocket_version.restype = c_char_p

    lib.colorocket_last_error.argtypes = []
    lib.colorocket_last_error.restype = c_char_p

    lib.colorocket_last_error_code.argtypes = []
    lib.colorocket_last_error_code.restype = c_int32

    lib.colorocket_module_dir.argtypes = [c_char_p, c_int32]
    lib.colorocket_module_dir.restype = c_int32

    lib.colorocket_buffer_free.argtypes = [c_buf_p]
    lib.colorocket_buffer_free.restype = None

    # General ICC (3)
    lib.colorocket_icc_probe.argtypes = [c_uint8_p, c_size_t, c_int32, c_prof_p]
    lib.colorocket_icc_probe.restype = c_int32

    lib.colorocket_icc_transform_rgba.argtypes = [
        c_uint8_p, c_size_t, c_uint8_p, c_size_t,
        c_uint8_p, c_uint32, c_uint32, c_int32, c_int32, c_int32,
        c_uint8_p, c_size_t,
    ]
    lib.colorocket_icc_transform_rgba.restype = c_int32

    lib.colorocket_icc_cmy_to_srgb_preview.argtypes = [
        c_uint8_p, c_size_t, c_uint8_p, c_uint8_p, c_uint8_p,
        c_uint32, c_uint32, c_int32, c_uint8_p, c_size_t, c_char_p, c_size_t,
    ]
    lib.colorocket_icc_cmy_to_srgb_preview.restype = c_int32

    # General Image & Geometry (8)
    lib.colorocket_img_rgba_to_rgb_white.argtypes = [c_uint8_p, c_size_t, c_uint8_p, c_size_t]
    lib.colorocket_img_rgba_to_rgb_white.restype = c_int32

    lib.colorocket_img_rgb_to_cmyk_planes.argtypes = [
        c_uint8_p, c_uint32, c_uint32,
        c_uint8_p, c_uint8_p, c_uint8_p, c_uint8_p, c_size_t,
    ]
    lib.colorocket_img_rgb_to_cmyk_planes.restype = c_int32

    lib.colorocket_img_rgb_to_cmy_planes.argtypes = [
        c_uint8_p, c_uint32, c_uint32,
        c_uint8_p, c_uint8_p, c_uint8_p, c_size_t,
    ]
    lib.colorocket_img_rgb_to_cmy_planes.restype = c_int32

    lib.colorocket_img_rgb_to_mono_darkness.argtypes = [
        c_uint8_p, c_uint32, c_uint32, c_uint8_p, c_size_t,
    ]
    lib.colorocket_img_rgb_to_mono_darkness.restype = c_int32

    lib.colorocket_img_vertical_line_beautify.argtypes = [
        c_uint8_p, c_uint32, c_uint32, c_uint8_p, c_size_t,
    ]
    lib.colorocket_img_vertical_line_beautify.restype = c_int32

    lib.colorocket_img_canvas_geometry.argtypes = [c_geom_req_p, c_geom_p]
    lib.colorocket_img_canvas_geometry.restype = c_int32

    lib.colorocket_img_exif_orientation.argtypes = [c_void_p, c_size_t, c_int32_p]
    lib.colorocket_img_exif_orientation.restype = c_int32

    lib.colorocket_img_apply_orientation.argtypes = [
        c_uint8_p, c_int32, c_int32, c_int32, c_uint8_p, c_size_t, c_int32_p, c_int32_p,
    ]
    lib.colorocket_img_apply_orientation.restype = c_int32

    # Halftoning & Bit Packing (4)
    lib.colorocket_halftone_dither.argtypes = [
        c_int32, c_uint8_p, c_uint32, c_uint32, c_uint8, c_uint8, c_uint8_p, c_size_t,
    ]
    lib.colorocket_halftone_dither.restype = c_int32

    lib.colorocket_halftone_dither_strip.argtypes = [
        c_int32, c_uint8_p, c_uint32, c_uint32, c_int32, c_uint8, c_uint8,
        c_uint32, c_int32_p, c_size_t, c_uint8_p, c_size_t,
    ]
    lib.colorocket_halftone_dither_strip.restype = c_int32

    lib.colorocket_halftone_pack_bits_msb.argtypes = [
        c_uint8_p, c_uint32, c_uint32, c_uint8, c_plane_p,
    ]
    lib.colorocket_halftone_pack_bits_msb.restype = c_int32

    lib.colorocket_halftone_unpack_bits_msb.argtypes = [
        c_plane_p, c_uint32, c_uint8_p, c_size_t,
    ]
    lib.colorocket_halftone_unpack_bits_msb.restype = c_int32

    # Print Compression Codecs (4)
    lib.colorocket_codec_t82_encode_band.argtypes = [
        c_uint8_p, c_size_t, c_uint32, c_uint32, c_uint32, c_buf_p,
    ]
    lib.colorocket_codec_t82_encode_band.restype = c_int32

    lib.colorocket_codec_t82_decode_band.argtypes = [
        c_uint8_p, c_size_t, c_uint32, c_uint32, c_uint32, c_uint8_p, c_size_t,
    ]
    lib.colorocket_codec_t82_decode_band.restype = c_int32

    lib.colorocket_codec_lzo1x_compress.argtypes = [c_uint8_p, c_size_t, c_buf_p]
    lib.colorocket_codec_lzo1x_compress.restype = c_int32

    lib.colorocket_codec_lzo1x_decompress.argtypes = [
        c_uint8_p, c_size_t, c_size_t, c_uint8_p, c_size_t,
    ]
    lib.colorocket_codec_lzo1x_decompress.restype = c_int32

    # Sublimation Planes (5)
    lib.colorocket_sublim_encode_ymc.argtypes = [
        c_uint8_p, c_uint32, c_uint32, c_uint8_p, c_uint8_p, c_uint8_p, c_size_t,
    ]
    lib.colorocket_sublim_encode_ymc.restype = c_int32

    lib.colorocket_sublim_encode_k_plane.argtypes = [c_uint8_p, c_uint32, c_uint32, c_buf_p]
    lib.colorocket_sublim_encode_k_plane.restype = c_int32

    lib.colorocket_sublim_encode_o_plane.argtypes = [c_ribbon_p, c_buf_p]
    lib.colorocket_sublim_encode_o_plane.restype = c_int32

    lib.colorocket_sublim_encode_s_plane.argtypes = [c_uint8_p, c_size_t, c_ribbon_p, c_buf_p]
    lib.colorocket_sublim_encode_s_plane.restype = c_int32

    lib.colorocket_sublim_encode_w_plane.argtypes = [c_uint8_p, c_size_t, c_ribbon_p, c_buf_p]
    lib.colorocket_sublim_encode_w_plane.restype = c_int32

    # Proprietary Thermal rgb2cmy (13)
    lib.colorocket_thermal_options_init.argtypes = [c_opt_p]
    lib.colorocket_thermal_options_init.restype = None

    lib.colorocket_thermal_options_init_ex.argtypes = [c_opt_p, c_size_t]
    lib.colorocket_thermal_options_init_ex.restype = None

    lib.colorocket_thermal_create.argtypes = [c_opt_p]
    lib.colorocket_thermal_create.restype = c_void_p

    lib.colorocket_thermal_create_ex.argtypes = [
        c_opt_p, c_void_p, c_size_t, c_void_p, c_size_t, ctypes.POINTER(c_void_p),
    ]
    lib.colorocket_thermal_create_ex.restype = c_int32

    lib.colorocket_thermal_create_with_backend.argtypes = [
        c_opt_p, c_void_p, c_size_t, c_void_p, c_size_t, c_int32, ctypes.POINTER(c_void_p),
    ]
    lib.colorocket_thermal_create_with_backend.restype = c_int32

    lib.colorocket_thermal_destroy.argtypes = [c_void_p]
    lib.colorocket_thermal_destroy.restype = None

    lib.colorocket_thermal_describe.argtypes = [c_void_p]
    lib.colorocket_thermal_describe.restype = c_char_p

    lib.colorocket_thermal_notes.argtypes = [c_void_p]
    lib.colorocket_thermal_notes.restype = c_char_p

    lib.colorocket_thermal_out_size.argtypes = [c_void_p, c_int32, c_int32, c_int32_p, c_int32_p]
    lib.colorocket_thermal_out_size.restype = c_int32

    lib.colorocket_thermal_run.argtypes = [
        c_void_p, c_uint8_p, c_int32, c_int32, c_uint8_p, c_size_t, c_int32_p, c_int32_p,
    ]
    lib.colorocket_thermal_run.restype = c_int32

    lib.colorocket_thermal_run_ex.argtypes = [
        c_void_p, c_uint8_p, c_int32, c_int32, c_size_t, c_int32,
        c_uint8_p, c_size_t, c_int32_p, c_int32_p,
    ]
    lib.colorocket_thermal_run_ex.restype = c_int32

    lib.colorocket_thermal_preview.argtypes = [
        c_void_p, c_uint8_p, c_int32, c_int32, c_uint8_p, c_size_t, c_char_p, c_size_t,
    ]
    lib.colorocket_thermal_preview.restype = c_int32

    lib.colorocket_thermal_convert.argtypes = [
        c_opt_p, c_uint8_p, c_int32, c_int32, c_uint8_p, c_size_t, c_int32_p, c_int32_p,
    ]
    lib.colorocket_thermal_convert.restype = c_int32

    return lib


def load_library(
    path: Optional[Union[str, os.PathLike[str]]] = None,
    *,
    auto_download: Optional[bool] = None,
    version: str = DEFAULT_VERSION,
    variant: str = DEFAULT_VARIANT,
    registry: Optional[str] = None,
    cache_dir: Optional[Union[str, os.PathLike[str]]] = None,
) -> ctypes.CDLL:
    """Load and cache `libcolorocket` from an explicit path, env var, local cache, or registry."""
    global _LIB
    if path is None and _LIB is not None and registry is None and cache_dir is None:
        return _LIB

    candidates: List[str] = []
    if path is not None:
        candidates.append(str(path))
    else:
        env_path = os.environ.get("COLOROCKET_LIB_PATH")
        if env_path:
            candidates.append(env_path)
        env_dir = os.environ.get("COLOROCKET_LIB_DIR")
        if env_dir:
            for name in platform_lib_names():
                candidates.append(str(Path(env_dir) / name))
        pkg_dir = Path(__file__).resolve().parent
        for base in (pkg_dir, pkg_dir.parent.parent / "dist" / "lib"):
            for name in platform_lib_names():
                p = base / name
                if p.exists():
                    candidates.append(str(p))
        found = ctypes.util.find_library("colorocket")
        if found:
            candidates.append(found)
        candidates.extend(platform_lib_names())

    last_err: Optional[OSError] = None
    for cand in candidates:
        try:
            lib = _configure_signatures(ctypes.CDLL(cand))
            if path is None:
                _LIB = lib
            return lib
        except OSError as exc:
            last_err = exc

    should_download = (
        auto_download
        if auto_download is not None
        else os.environ.get("COLOROCKET_AUTO_DOWNLOAD", "0") == "1"
    )
    if should_download:
        resolved = ensure_library(
            version=version,
            variant=variant,
            registry=registry,
            cache_dir=cache_dir,
        )
        lib = _configure_signatures(ctypes.CDLL(str(resolved)))
        if path is None:
            _LIB = lib
        return lib

    raise OSError(
        "Unable to load libcolorocket shared library. "
        "Set COLOROCKET_LIB_PATH=/path/to/libcolorocket.so (or .dylib/.dll), "
        "COLOROCKET_LIB_DIR=/path/to/dir, or pass auto_download=True / COLOROCKET_AUTO_DOWNLOAD=1 "
        f"(registry: {resolve_registry(registry)}). Last error: {last_err}"
    )


def _last_error(lib: ctypes.CDLL) -> str:
    raw = lib.colorocket_last_error()
    return raw.decode("utf-8", errors="replace") if raw else ""


def _check_rc(lib: ctypes.CDLL, rc: int) -> None:
    if rc != COLOROCKET_OK:
        raise ColorocketError(rc, _last_error(lib))


def _u8_ptr(data: Optional[Union[bytes, bytearray, memoryview]]):
    if not data:
        return None, 0
    arr = (ctypes.c_uint8 * len(data)).from_buffer_copy(data)
    return arr, len(data)


def _take_c_buffer(lib: ctypes.CDLL, buf: _CColorocketBuffer) -> bytes:
    try:
        if not buf.data or buf.len == 0:
            return b""
        return ctypes.string_at(buf.data, buf.len)
    finally:
        lib.colorocket_buffer_free(ctypes.byref(buf))


# ---------------------------------------------------------------------------
# Structured Data Types
# ---------------------------------------------------------------------------

BytesLike = Union[bytes, bytearray, memoryview]


@dataclass(frozen=True)
class ProfileInfo:
    colorspace: str
    device_class: str
    pcs: str
    description: str
    channels: int


@dataclass(frozen=True)
class PreviewImage:
    rgb: bytes
    width: int
    height: int
    method: str


@dataclass(frozen=True)
class CmykPlanes:
    c: bytes
    m: bytes
    y: bytes
    k: bytes
    width: int
    height: int


@dataclass(frozen=True)
class CmyPlanes:
    c: bytes
    m: bytes
    y: bytes
    width: int
    height: int


@dataclass(frozen=True)
class YmcPlanes:
    y: bytes
    m: bytes
    c: bytes
    width: int
    height: int


@dataclass(frozen=True)
class PackedBitPlane:
    packed_bits: bytes
    aligned_width: int
    stride: int
    rows: int
    dot_count: int


@dataclass(frozen=True)
class CanvasRect:
    x: int
    y: int
    width: int
    height: int


@dataclass(frozen=True)
class CanvasGeometryRequest:
    paper_width_mm: float
    paper_height_mm: float
    dpi_x: int
    dpi_y: int
    borderless: bool = False
    nup: int = 1
    src_width: int = 0
    src_height: int = 0
    round_page_dims: bool = False


@dataclass(frozen=True)
class CanvasGeometry:
    page_width_px: int
    page_height_px: int
    aligned_width_px: int
    canvas_width_px: int
    canvas_height_px: int
    nup_cols: int
    nup_rows: int
    nup_slots: int
    printable_rect: CanvasRect
    slot_rects: Tuple[CanvasRect, ...]
    rotate_source: bool


@dataclass(frozen=True)
class RibbonPlaneSpec:
    print_side: int
    width: int
    height: int
    ribbon_type: int
    print_mode: int
    half_offset: int = 0


@dataclass(frozen=True)
class ThermalResult:
    planes: bytes
    width: int
    height: int


@dataclass
class ThermalConfig:
    enabled: Optional[bool] = None
    mode: Optional[ThermalMode] = None
    weight: Optional[float] = None
    keep_ratio: Optional[float] = None
    up3: Optional[float] = None
    up2: Optional[float] = None
    up2s: Optional[float] = None
    up1: Optional[float] = None
    up1s: Optional[float] = None
    cur: Optional[float] = None
    dn: Optional[float] = None


@dataclass
class ThermalOptions:
    """High-level options mirroring `colorocket_thermal_options`."""

    frame_width: Optional[int] = None
    frame_height: Optional[int] = None
    fit_enabled: Optional[bool] = None
    fit_basis: Optional[FitBasis] = None
    rotate_landscape: Optional[bool] = None
    paper_rgb: Optional[Tuple[int, int, int]] = None

    sharpen_enabled: Optional[bool] = None
    sharpen_radius: Optional[int] = None
    sharpen_threshold: Optional[int] = None
    sharpen_amount: Optional[float] = None
    sharpen_sigma: Optional[float] = None

    src_profile: Optional[Union[str, os.PathLike[str]]] = None
    dst_profile: Optional[Union[str, os.PathLike[str]]] = None
    intent: Optional[IccIntent] = None
    black_point_compensation: Optional[bool] = None
    no_precalc: Optional[bool] = None
    black_mode: Optional[BlackMode] = None
    black_weight: Optional[Tuple[float, float, float]] = None

    lut_enabled: Optional[bool] = None
    channel_order: Optional[Tuple[int, int, int]] = None
    lut_file: Optional[Union[str, os.PathLike[str]]] = None

    thermal: Optional[Sequence[ThermalConfig]] = None

    def _to_c_struct(self, lib: ctypes.CDLL) -> Tuple[_CColorocketThermalOptions, List[bytes]]:
        raw = _CColorocketThermalOptions()
        lib.colorocket_thermal_options_init(ctypes.byref(raw))
        keepalive: List[bytes] = []

        if self.frame_width is not None:
            raw.frame_width = int(self.frame_width)
        if self.frame_height is not None:
            raw.frame_height = int(self.frame_height)
        if self.fit_enabled is not None:
            raw.fit_enabled = 1 if self.fit_enabled else 0
        if self.fit_basis is not None:
            raw.fit_basis = int(self.fit_basis)
        if self.rotate_landscape is not None:
            raw.rotate_landscape = 1 if self.rotate_landscape else 0
        if self.paper_rgb is not None:
            raw.paper_rgb = (ctypes.c_uint8 * 3)(*self.paper_rgb)

        if self.sharpen_enabled is not None:
            raw.sharpen_enabled = 1 if self.sharpen_enabled else 0
        if self.sharpen_radius is not None:
            raw.sharpen_radius = int(self.sharpen_radius)
        if self.sharpen_threshold is not None:
            raw.sharpen_threshold = int(self.sharpen_threshold)
        if self.sharpen_amount is not None:
            raw.sharpen_amount = float(self.sharpen_amount)
        if self.sharpen_sigma is not None:
            raw.sharpen_sigma = float(self.sharpen_sigma)

        if self.src_profile is not None:
            b = os.fsencode(self.src_profile)
            keepalive.append(b)
            raw.src_profile = b
        if self.dst_profile is not None:
            b = os.fsencode(self.dst_profile)
            keepalive.append(b)
            raw.dst_profile = b
        if self.intent is not None:
            raw.intent = int(self.intent)
        if self.black_point_compensation is not None:
            raw.black_point_compensation = 1 if self.black_point_compensation else 0
        if self.no_precalc is not None:
            raw.no_precalc = 1 if self.no_precalc else 0
        if self.black_mode is not None:
            raw.black_mode = int(self.black_mode)
        if self.black_weight is not None:
            raw.black_weight = (ctypes.c_double * 3)(*self.black_weight)

        if self.lut_enabled is not None:
            raw.lut_enabled = 1 if self.lut_enabled else 0
        if self.channel_order is not None:
            raw.channel_order = (ctypes.c_int32 * 3)(*self.channel_order)
        if self.lut_file is not None:
            b = os.fsencode(self.lut_file)
            keepalive.append(b)
            raw.lut_file = b

        if self.thermal is not None:
            if len(self.thermal) != 3:
                raise ValueError("thermal must contain exactly 3 ThermalConfig entries (C, M, Y)")
            for idx, cfg in enumerate(self.thermal):
                dst = raw.thermal[idx]
                if cfg.enabled is not None:
                    dst.enabled = 1 if cfg.enabled else 0
                if cfg.mode is not None:
                    dst.mode = int(cfg.mode)
                if cfg.weight is not None:
                    dst.weight = float(cfg.weight)
                if cfg.keep_ratio is not None:
                    dst.keep_ratio = float(cfg.keep_ratio)
                for tap in ("up3", "up2", "up2s", "up1", "up1s", "cur", "dn"):
                    val = getattr(cfg, tap)
                    if val is not None:
                        setattr(dst, tap, float(val))

        return raw, keepalive


ColorocketOptions = ThermalOptions


# ---------------------------------------------------------------------------
# Namespaces (6 isolated modules)
# ---------------------------------------------------------------------------


class ColorNamespace:
    """General ICC color management (`colorocket_icc_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def probe_profile(
        self,
        icc_data: BytesLike,
        *,
        backend: IccBackend = IccBackend.DEFAULT,
    ) -> ProfileInfo:
        buf, length = _u8_ptr(icc_data)
        info = _CColorocketProfileInfo()
        rc = self._lib.colorocket_icc_probe(buf, length, int(backend), ctypes.byref(info))
        _check_rc(self._lib, rc)
        return ProfileInfo(
            colorspace=info.colorspace.decode("utf-8", errors="replace").rstrip("\x00"),
            device_class=info.device_class.decode("utf-8", errors="replace").rstrip("\x00"),
            pcs=info.pcs.decode("utf-8", errors="replace").rstrip("\x00"),
            description=info.description.decode("utf-8", errors="replace").rstrip("\x00"),
            channels=int(info.channels),
        )

    def icc_transform_rgba(
        self,
        rgba_in: BytesLike,
        width: int,
        height: int,
        dst_icc: BytesLike,
        *,
        src_icc: Optional[BytesLike] = None,
        intent: IccIntent = IccIntent.PERCEPTUAL,
        bpc: bool = True,
        backend: IccBackend = IccBackend.DEFAULT,
    ) -> bytes:
        src_buf, src_len = _u8_ptr(src_icc)
        dst_buf, dst_len = _u8_ptr(dst_icc)
        in_buf, _ = _u8_ptr(rgba_in)
        out_size = int(width) * int(height) * 4
        out_buf = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_icc_transform_rgba(
            src_buf, src_len,
            dst_buf, dst_len,
            in_buf, int(width), int(height),
            int(intent), 1 if bpc else 0, int(backend),
            out_buf, out_size,
        )
        _check_rc(self._lib, rc)
        return bytes(out_buf)

    def cmy_to_srgb_preview(
        self,
        c: BytesLike,
        m: BytesLike,
        y: BytesLike,
        width: int,
        height: int,
        *,
        dst_icc: Optional[BytesLike] = None,
        backend: IccBackend = IccBackend.DEFAULT,
    ) -> PreviewImage:
        icc_buf, icc_len = _u8_ptr(dst_icc)
        c_buf, _ = _u8_ptr(c)
        m_buf, _ = _u8_ptr(m)
        y_buf, _ = _u8_ptr(y)
        out_size = int(width) * int(height) * 3
        rgb_out = (ctypes.c_uint8 * out_size)()
        method_buf = ctypes.create_string_buffer(64)
        rc = self._lib.colorocket_icc_cmy_to_srgb_preview(
            icc_buf, icc_len, c_buf, m_buf, y_buf,
            int(width), int(height), int(backend),
            rgb_out, out_size, method_buf, 64,
        )
        _check_rc(self._lib, rc)
        return PreviewImage(
            rgb=bytes(rgb_out),
            width=int(width),
            height=int(height),
            method=method_buf.value.decode("utf-8", errors="replace"),
        )


class ImageNamespace:
    """General print image processing & geometry (`colorocket_img_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def rgba_to_rgb_white(self, rgba_in: BytesLike, pixel_count: int) -> bytes:
        in_buf, _ = _u8_ptr(rgba_in)
        out_size = int(pixel_count) * 3
        out_buf = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_img_rgba_to_rgb_white(in_buf, int(pixel_count), out_buf, out_size)
        _check_rc(self._lib, rc)
        return bytes(out_buf)

    def rgb_to_cmyk_planes(self, rgb_in: BytesLike, width: int, height: int) -> CmykPlanes:
        in_buf, _ = _u8_ptr(rgb_in)
        plane_size = int(width) * int(height)
        c_buf = (ctypes.c_uint8 * plane_size)()
        m_buf = (ctypes.c_uint8 * plane_size)()
        y_buf = (ctypes.c_uint8 * plane_size)()
        k_buf = (ctypes.c_uint8 * plane_size)()
        rc = self._lib.colorocket_img_rgb_to_cmyk_planes(
            in_buf, int(width), int(height), c_buf, m_buf, y_buf, k_buf, plane_size
        )
        _check_rc(self._lib, rc)
        return CmykPlanes(bytes(c_buf), bytes(m_buf), bytes(y_buf), bytes(k_buf), int(width), int(height))

    def rgb_to_cmy_planes(self, rgb_in: BytesLike, width: int, height: int) -> CmyPlanes:
        in_buf, _ = _u8_ptr(rgb_in)
        plane_size = int(width) * int(height)
        c_buf = (ctypes.c_uint8 * plane_size)()
        m_buf = (ctypes.c_uint8 * plane_size)()
        y_buf = (ctypes.c_uint8 * plane_size)()
        rc = self._lib.colorocket_img_rgb_to_cmy_planes(
            in_buf, int(width), int(height), c_buf, m_buf, y_buf, plane_size
        )
        _check_rc(self._lib, rc)
        return CmyPlanes(bytes(c_buf), bytes(m_buf), bytes(y_buf), int(width), int(height))

    def rgb_to_mono_darkness(self, rgb_in: BytesLike, width: int, height: int) -> bytes:
        in_buf, _ = _u8_ptr(rgb_in)
        out_size = int(width) * int(height)
        out_buf = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_img_rgb_to_mono_darkness(in_buf, int(width), int(height), out_buf, out_size)
        _check_rc(self._lib, rc)
        return bytes(out_buf)

    def vertical_line_beautify(self, rgba_in: BytesLike, width: int, height: int) -> bytes:
        in_buf, _ = _u8_ptr(rgba_in)
        out_size = int(width) * int(height) * 4
        out_buf = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_img_vertical_line_beautify(in_buf, int(width), int(height), out_buf, out_size)
        _check_rc(self._lib, rc)
        return bytes(out_buf)

    def compute_canvas_geometry(self, req: CanvasGeometryRequest) -> CanvasGeometry:
        c_req = _CColorocketCanvasGeometryRequest(
            paper_width_mm=float(req.paper_width_mm),
            paper_height_mm=float(req.paper_height_mm),
            dpi_x=int(req.dpi_x),
            dpi_y=int(req.dpi_y),
            borderless=1 if req.borderless else 0,
            nup=int(req.nup),
            src_width=int(req.src_width),
            src_height=int(req.src_height),
            round_page_dims=1 if req.round_page_dims else 0,
        )
        c_geom = _CColorocketCanvasGeometry()
        rc = self._lib.colorocket_img_canvas_geometry(ctypes.byref(c_req), ctypes.byref(c_geom))
        _check_rc(self._lib, rc)
        slots = tuple(
            CanvasRect(
                x=int(c_geom.slot_rects[i].x),
                y=int(c_geom.slot_rects[i].y),
                width=int(c_geom.slot_rects[i].width),
                height=int(c_geom.slot_rects[i].height),
            )
            for i in range(int(c_geom.slot_count))
        )
        pr = c_geom.printable_rect
        return CanvasGeometry(
            page_width_px=int(c_geom.page_width_px),
            page_height_px=int(c_geom.page_height_px),
            aligned_width_px=int(c_geom.aligned_width_px),
            canvas_width_px=int(c_geom.canvas_width_px),
            canvas_height_px=int(c_geom.canvas_height_px),
            nup_cols=int(c_geom.nup_cols),
            nup_rows=int(c_geom.nup_rows),
            nup_slots=int(c_geom.nup_slots),
            printable_rect=CanvasRect(int(pr.x), int(pr.y), int(pr.width), int(pr.height)),
            slot_rects=slots,
            rotate_source=bool(c_geom.rotate_source),
        )

    def exif_orientation(self, data: BytesLike) -> int:
        buf = ctypes.create_string_buffer(bytes(data), len(data))
        orientation = ctypes.c_int32(1)
        rc = self._lib.colorocket_img_exif_orientation(
            ctypes.cast(buf, ctypes.c_void_p), len(data), ctypes.byref(orientation)
        )
        _check_rc(self._lib, rc)
        return int(orientation.value)

    def apply_orientation(
        self, rgb: BytesLike, width: int, height: int, orientation: int
    ) -> Tuple[bytes, int, int]:
        out_size = int(width) * int(height) * 3
        src, _ = _u8_ptr(rgb)
        dst = (ctypes.c_uint8 * out_size)()
        out_w = ctypes.c_int32(0)
        out_h = ctypes.c_int32(0)
        rc = self._lib.colorocket_img_apply_orientation(
            src, int(width), int(height), int(orientation),
            dst, out_size, ctypes.byref(out_w), ctypes.byref(out_h),
        )
        _check_rc(self._lib, rc)
        return bytes(dst), int(out_w.value), int(out_h.value)


class HalftoneNamespace:
    """Dithering & 1-bit MSB plane packing (`colorocket_halftone_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def dither(
        self,
        algo: DitherAlgorithm,
        buf_in: BytesLike,
        width: int,
        height: int,
        *,
        channels: int = 1,
        threshold: int = 128,
    ) -> bytes:
        src, _ = _u8_ptr(buf_in)
        out_size = int(width) * int(height) * int(channels)
        dst = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_halftone_dither(
            int(algo), src, int(width), int(height), int(channels), int(threshold), dst, out_size
        )
        _check_rc(self._lib, rc)
        return bytes(dst)

    def dither_strip(
        self,
        algo: DitherAlgorithm,
        buf_in: BytesLike,
        width: int,
        rows: int,
        *,
        has_next_row: bool = False,
        channels: int = 1,
        threshold: int = 128,
        row_offset: int = 0,
        carry_err_row: Optional[List[int]] = None,
    ) -> Tuple[bytes, Optional[List[int]]]:
        src, _ = _u8_ptr(buf_in)
        eff_rows = int(rows) + (1 if has_next_row else 0)
        out_size = eff_rows * int(width) * int(channels)
        dst = (ctypes.c_uint8 * out_size)()
        if carry_err_row is not None:
            c_carry = (ctypes.c_int32 * len(carry_err_row))(*carry_err_row)
            c_carry_len = len(carry_err_row)
        else:
            c_carry = None
            c_carry_len = 0
        rc = self._lib.colorocket_halftone_dither_strip(
            int(algo),
            src,
            int(width),
            int(rows),
            1 if has_next_row else 0,
            int(channels),
            int(threshold),
            int(row_offset),
            c_carry,
            c_carry_len,
            dst,
            out_size,
        )
        _check_rc(self._lib, rc)
        next_carry = list(c_carry) if c_carry is not None else None
        return bytes(dst), next_carry

    def pack_bits_msb(
        self,
        channel_in: BytesLike,
        width: int,
        rows: int,
        *,
        threshold: int = 128,
    ) -> PackedBitPlane:
        src, _ = _u8_ptr(channel_in)
        c_plane = _CColorocketPackedBitPlane()
        rc = self._lib.colorocket_halftone_pack_bits_msb(
            src, int(width), int(rows), int(threshold), ctypes.byref(c_plane)
        )
        _check_rc(self._lib, rc)
        packed_bytes = _take_c_buffer(self._lib, c_plane.packed_bits)
        return PackedBitPlane(
            packed_bits=packed_bytes,
            aligned_width=int(c_plane.aligned_width),
            stride=int(c_plane.stride),
            rows=int(c_plane.rows),
            dot_count=int(c_plane.dot_count),
        )

    def unpack_bits_msb(self, plane: PackedBitPlane, width: int) -> bytes:
        src, src_len = _u8_ptr(plane.packed_bits)
        c_plane = _CColorocketPackedBitPlane(
            packed_bits=_CColorocketBuffer(data=src, len=src_len),
            aligned_width=int(plane.aligned_width),
            stride=int(plane.stride),
            rows=int(plane.rows),
            dot_count=int(plane.dot_count),
        )
        out_size = int(width) * int(plane.rows)
        dst = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_halftone_unpack_bits_msb(
            ctypes.byref(c_plane), int(width), dst, out_size
        )
        _check_rc(self._lib, rc)
        return bytes(dst)


class CodecNamespace:
    """Print stream compression codecs (`colorocket_codec_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def t82_encode_band(
        self,
        packed_bits: BytesLike,
        aligned_width: int,
        rows: int,
        *,
        options: int = int(T82Options.DEFAULT),
    ) -> bytes:
        src, src_len = _u8_ptr(packed_bits)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_codec_t82_encode_band(
            src, src_len, int(aligned_width), int(rows), int(options), ctypes.byref(out_buf)
        )
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)

    def t82_decode_band(
        self,
        jbig_payload: BytesLike,
        aligned_width: int,
        rows: int,
        *,
        options: int = int(T82Options.DEFAULT),
    ) -> bytes:
        src, src_len = _u8_ptr(jbig_payload)
        stride = (int(aligned_width) + 7) // 8
        out_size = stride * int(rows)
        dst = (ctypes.c_uint8 * out_size)()
        rc = self._lib.colorocket_codec_t82_decode_band(
            src, src_len, int(aligned_width), int(rows), int(options), dst, out_size
        )
        _check_rc(self._lib, rc)
        return bytes(dst)

    def lzo1x_compress(self, data: BytesLike) -> bytes:
        src, src_len = _u8_ptr(data)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_codec_lzo1x_compress(src, src_len, ctypes.byref(out_buf))
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)

    def lzo1x_decompress(self, data: BytesLike, expected_len: int) -> bytes:
        src, src_len = _u8_ptr(data)
        dst = (ctypes.c_uint8 * int(expected_len))()
        rc = self._lib.colorocket_codec_lzo1x_decompress(
            src, src_len, int(expected_len), dst, int(expected_len)
        )
        _check_rc(self._lib, rc)
        return bytes(dst)


class SublimationNamespace:
    """Dye-sublimation ribbon plane encoders (`colorocket_sublim_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def encode_ymc(self, rgba: BytesLike, width: int, height: int) -> YmcPlanes:
        src, _ = _u8_ptr(rgba)
        plane_size = int(width) * int(height)
        y_buf = (ctypes.c_uint8 * plane_size)()
        m_buf = (ctypes.c_uint8 * plane_size)()
        c_buf = (ctypes.c_uint8 * plane_size)()
        rc = self._lib.colorocket_sublim_encode_ymc(
            src, int(width), int(height), y_buf, m_buf, c_buf, plane_size
        )
        _check_rc(self._lib, rc)
        return YmcPlanes(bytes(y_buf), bytes(m_buf), bytes(c_buf), int(width), int(height))

    def encode_k_plane(self, gray: BytesLike, width: int, height: int) -> bytes:
        src, _ = _u8_ptr(gray)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_sublim_encode_k_plane(
            src, int(width), int(height), ctypes.byref(out_buf)
        )
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)

    @staticmethod
    def _c_spec(spec: RibbonPlaneSpec) -> _CColorocketRibbonPlaneSpec:
        return _CColorocketRibbonPlaneSpec(
            print_side=int(spec.print_side),
            width=int(spec.width),
            height=int(spec.height),
            ribbon_type=int(spec.ribbon_type),
            print_mode=int(spec.print_mode),
            half_offset=int(spec.half_offset),
        )

    def encode_o_plane(self, spec: RibbonPlaneSpec) -> bytes:
        c_spec = self._c_spec(spec)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_sublim_encode_o_plane(ctypes.byref(c_spec), ctypes.byref(out_buf))
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)

    def encode_s_plane(self, gray: BytesLike, spec: RibbonPlaneSpec) -> bytes:
        src, src_len = _u8_ptr(gray)
        c_spec = self._c_spec(spec)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_sublim_encode_s_plane(
            src, src_len, ctypes.byref(c_spec), ctypes.byref(out_buf)
        )
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)

    def encode_w_plane(self, gray: BytesLike, spec: RibbonPlaneSpec) -> bytes:
        src, src_len = _u8_ptr(gray)
        c_spec = self._c_spec(spec)
        out_buf = _CColorocketBuffer()
        rc = self._lib.colorocket_sublim_encode_w_plane(
            src, src_len, ctypes.byref(c_spec), ctypes.byref(out_buf)
        )
        _check_rc(self._lib, rc)
        return _take_c_buffer(self._lib, out_buf)


class ThermalEngine:
    """Reusable `colorocket_thermal_engine` handle."""

    def __init__(
        self,
        options: Optional[ThermalOptions] = None,
        *,
        src_icc: Optional[bytes] = None,
        dst_icc: Optional[bytes] = None,
        backend: IccBackend = IccBackend.DEFAULT,
        lib: Optional[ctypes.CDLL] = None,
    ) -> None:
        self._lib = lib or load_library()
        self._handle: Optional[int] = None

        opts = options or ThermalOptions()
        c_opt, _keepalive = opts._to_c_struct(self._lib)

        src_buf = ctypes.create_string_buffer(src_icc, len(src_icc)) if src_icc else None
        dst_buf = ctypes.create_string_buffer(dst_icc, len(dst_icc)) if dst_icc else None
        out_handle = ctypes.c_void_p()

        rc = self._lib.colorocket_thermal_create_with_backend(
            ctypes.byref(c_opt),
            ctypes.cast(src_buf, ctypes.c_void_p) if src_buf is not None else None,
            len(src_icc) if src_icc else 0,
            ctypes.cast(dst_buf, ctypes.c_void_p) if dst_buf is not None else None,
            len(dst_icc) if dst_icc else 0,
            int(backend),
            ctypes.byref(out_handle),
        )
        _check_rc(self._lib, rc)
        self._handle = out_handle.value

    def close(self) -> None:
        if self._handle:
            self._lib.colorocket_thermal_destroy(ctypes.c_void_p(self._handle))
            self._handle = None

    def __del__(self) -> None:
        try:
            self.close()
        except Exception:
            pass

    def __enter__(self) -> "ThermalEngine":
        return self

    def __exit__(self, exc_type, exc, tb) -> None:
        self.close()

    def _ensure_open(self) -> ctypes.c_void_p:
        if not self._handle:
            raise ColorocketError(COLOROCKET_E_RUN, "engine has been closed")
        return ctypes.c_void_p(self._handle)

    def describe(self) -> str:
        raw = self._lib.colorocket_thermal_describe(self._ensure_open())
        return raw.decode("utf-8", errors="replace") if raw else ""

    def notes(self) -> str:
        raw = self._lib.colorocket_thermal_notes(self._ensure_open())
        return raw.decode("utf-8", errors="replace") if raw else ""

    def out_size(self, width: int, height: int) -> Tuple[int, int]:
        out_w = ctypes.c_int32(0)
        out_h = ctypes.c_int32(0)
        rc = self._lib.colorocket_thermal_out_size(
            self._ensure_open(), int(width), int(height), ctypes.byref(out_w), ctypes.byref(out_h)
        )
        _check_rc(self._lib, rc)
        return int(out_w.value), int(out_h.value)

    def run(self, rgb: BytesLike, width: int, height: int) -> ThermalResult:
        handle = self._ensure_open()
        out_w, out_h = self.out_size(width, height)
        out_size = out_w * out_h * 3
        src, _ = _u8_ptr(rgb)
        dst = (ctypes.c_uint8 * out_size)()
        actual_w = ctypes.c_int32(0)
        actual_h = ctypes.c_int32(0)
        rc = self._lib.colorocket_thermal_run(
            handle, src, int(width), int(height), dst, out_size,
            ctypes.byref(actual_w), ctypes.byref(actual_h),
        )
        _check_rc(self._lib, rc)
        return ThermalResult(bytes(dst), int(actual_w.value), int(actual_h.value))

    def run_ex(
        self,
        pixels: BytesLike,
        width: int,
        height: int,
        *,
        stride: int = 0,
        pixel_format: PixelFormat = PixelFormat.RGB8,
    ) -> ThermalResult:
        handle = self._ensure_open()
        out_w, out_h = self.out_size(width, height)
        out_size = out_w * out_h * 3
        src, _ = _u8_ptr(pixels)
        dst = (ctypes.c_uint8 * out_size)()
        actual_w = ctypes.c_int32(0)
        actual_h = ctypes.c_int32(0)
        rc = self._lib.colorocket_thermal_run_ex(
            handle, src, int(width), int(height), int(stride), int(pixel_format),
            dst, out_size, ctypes.byref(actual_w), ctypes.byref(actual_h),
        )
        _check_rc(self._lib, rc)
        return ThermalResult(bytes(dst), int(actual_w.value), int(actual_h.value))

    def preview(self, result: Union[ThermalResult, BytesLike], width: Optional[int] = None, height: Optional[int] = None) -> PreviewImage:
        handle = self._ensure_open()
        if isinstance(result, ThermalResult):
            planes = result.planes
            w = result.width
            h = result.height
        else:
            if width is None or height is None:
                raise ValueError("width and height are required when passing raw planes bytes")
            planes = result
            w = int(width)
            h = int(height)
        src, _ = _u8_ptr(planes)
        out_size = w * h * 3
        rgb_out = (ctypes.c_uint8 * out_size)()
        method_buf = ctypes.create_string_buffer(64)
        rc = self._lib.colorocket_thermal_preview(
            handle, src, w, h, rgb_out, out_size, method_buf, 64
        )
        _check_rc(self._lib, rc)
        return PreviewImage(
            rgb=bytes(rgb_out),
            width=w,
            height=h,
            method=method_buf.value.decode("utf-8", errors="replace"),
        )


ColorocketEngine = ThermalEngine


class ThermalNamespace:
    """Proprietary thermal `rgb2cmy` pipeline (`colorocket_thermal_*`)."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib

    def create_engine(
        self,
        options: Optional[ThermalOptions] = None,
        *,
        src_icc: Optional[bytes] = None,
        dst_icc: Optional[bytes] = None,
        backend: IccBackend = IccBackend.DEFAULT,
    ) -> ThermalEngine:
        return ThermalEngine(
            options, src_icc=src_icc, dst_icc=dst_icc, backend=backend, lib=self._lib
        )

    def convert(
        self,
        rgb: BytesLike,
        width: int,
        height: int,
        options: Optional[ThermalOptions] = None,
    ) -> ThermalResult:
        opts = options or ThermalOptions()
        c_opt, _keepalive = opts._to_c_struct(self._lib)
        out_w = c_opt.frame_width if c_opt.fit_enabled else int(width)
        out_h = c_opt.frame_height if c_opt.fit_enabled else int(height)
        out_size = out_w * out_h * 3
        src, _ = _u8_ptr(rgb)
        dst = (ctypes.c_uint8 * out_size)()
        actual_w = ctypes.c_int32(0)
        actual_h = ctypes.c_int32(0)
        rc = self._lib.colorocket_thermal_convert(
            ctypes.byref(c_opt), src, int(width), int(height),
            dst, out_size, ctypes.byref(actual_w), ctypes.byref(actual_h),
        )
        _check_rc(self._lib, rc)
        return ThermalResult(bytes(dst), int(actual_w.value), int(actual_h.value))


class Colorocket:
    """Unified v2.0 root handle exposing all 6 isolated namespaces."""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self._lib = lib
        self.color = ColorNamespace(lib)
        self.image = ImageNamespace(lib)
        self.halftone = HalftoneNamespace(lib)
        self.codec = CodecNamespace(lib)
        self.sublimation = SublimationNamespace(lib)
        self.thermal = ThermalNamespace(lib)

    @classmethod
    def open(
        cls,
        *,
        version: str = DEFAULT_VERSION,
        variant: str = DEFAULT_VARIANT,
        registry: Optional[str] = None,
        lib_path: Optional[Union[str, os.PathLike[str]]] = None,
        auto_download: Optional[bool] = None,
        cache_dir: Optional[Union[str, os.PathLike[str]]] = None,
    ) -> "Colorocket":
        lib = load_library(
            lib_path,
            auto_download=auto_download,
            version=version,
            variant=variant,
            registry=registry,
            cache_dir=cache_dir,
        )
        return cls(lib)

    def version(self) -> str:
        raw = self._lib.colorocket_version()
        return raw.decode("utf-8", errors="replace") if raw else ""

    def module_dir(self) -> str:
        buf = ctypes.create_string_buffer(1024)
        rc = self._lib.colorocket_module_dir(buf, 1024)
        _check_rc(self._lib, rc)
        return buf.value.decode("utf-8", errors="replace")


def version(*, lib: Optional[ctypes.CDLL] = None) -> str:
    l = lib or load_library()
    raw = l.colorocket_version()
    return raw.decode("utf-8", errors="replace") if raw else ""
