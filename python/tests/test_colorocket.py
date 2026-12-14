"""End-to-end dynamic-library unit tests for the `colorocket` v2.0 Python SDK."""

from __future__ import annotations

import hashlib
import http.server
import io
import os
import sys
import tarfile
import tempfile
import threading
import unittest
from pathlib import Path

PYTHON_ROOT = Path(__file__).resolve().parents[1]
if str(PYTHON_ROOT) not in sys.path:
    sys.path.insert(0, str(PYTHON_ROOT))

from colorocket import (  # noqa: E402
    COLOROCKET_E_ARG,
    COLOROCKET_E_CONFIG,
    DEFAULT_REGISTRY,
    CanvasGeometryRequest,
    Colorocket,
    ColorocketError,
    ColorocketResolver,
    DitherAlgorithm,
    IccBackend,
    IccIntent,
    PixelFormat,
    RibbonPlaneSpec,
    T82Options,
    ThermalConfig,
    ThermalOptions,
    resolve_registry,
)
from colorocket.resolver import platform_lib_names  # noqa: E402


def _find_test_profile() -> Path:
    for var in ("COLOROCKET_TEST_PROFILE", "COLOROCKET_TEST_ICC"):
        env_p = os.environ.get(var)
        if env_p and Path(env_p).exists():
            return Path(env_p)
    raise unittest.SkipTest(
        "ICC profile not set; set COLOROCKET_TEST_PROFILE=/path/to/profile.icm"
    )


def _make_sample_rgb(w: int, h: int) -> bytes:
    out = bytearray(w * h * 3)
    for y in range(h):
        for x in range(w):
            i = (y * w + x) * 3
            out[i] = (x * 37 + 15) % 256
            out[i + 1] = (y * 53 + 25) % 256
            out[i + 2] = ((x + y) * 29 + 40) % 256
    return bytes(out)


def _make_sample_rgba(w: int, h: int, alpha: int = 255) -> bytes:
    rgb = _make_sample_rgb(w, h)
    out = bytearray(w * h * 4)
    for i in range(w * h):
        out[i * 4 : i * 4 + 3] = rgb[i * 3 : i * 3 + 3]
        out[i * 4 + 3] = alpha
    return bytes(out)


class ColorocketSdkV2Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.sdk = Colorocket.open()
        cls.profile_path = _find_test_profile()
        cls.profile_bytes = cls.profile_path.read_bytes()

    def test_version_and_module_dir(self) -> None:
        ver = self.sdk.version()
        self.assertTrue(ver.startswith("2."), f"expected 2.x version, got {ver!r}")
        mdir = self.sdk.module_dir()
        self.assertTrue(len(mdir) > 0)

    def test_color_namespace(self) -> None:
        info = self.sdk.color.probe_profile(self.profile_bytes)
        self.assertGreaterEqual(info.channels, 3)
        self.assertTrue(len(info.colorspace) > 0)

        w, h = 4, 3
        rgba = _make_sample_rgba(w, h, alpha=200)
        # Transform RGBA using dst_icc=cmy_device or fallback check; probe first.
        # For reverse CMY -> sRGB preview:
        c = bytes([10, 20, 30, 40] * 3)
        m = bytes([50, 60, 70, 80] * 3)
        y = bytes([90, 100, 110, 120] * 3)
        prev_icc = self.sdk.color.cmy_to_srgb_preview(
            c, m, y, w, h, dst_icc=self.profile_bytes
        )
        self.assertEqual((prev_icc.width, prev_icc.height), (w, h))
        self.assertEqual(len(prev_icc.rgb), w * h * 3)
        self.assertTrue(len(prev_icc.method) > 0)

        prev_fallback = self.sdk.color.cmy_to_srgb_preview(c, m, y, w, h)
        self.assertEqual(prev_fallback.method, "1-CMY")
        self.assertEqual(prev_fallback.rgb[0], 255 - c[0])
        self.assertEqual(prev_fallback.rgb[1], 255 - m[0])
        self.assertEqual(prev_fallback.rgb[2], 255 - y[0])

        # Verify icc_transform_rgba preserves alpha when an RGB profile is available,
        # or raises ColorocketError(COLOROCKET_E_CONFIG) on non-RGB dst profile.
        try:
            out_rgba = self.sdk.color.icc_transform_rgba(
                rgba, w, h, self.profile_bytes, intent=IccIntent.PERCEPTUAL, bpc=True
            )
            self.assertEqual(len(out_rgba), len(rgba))
            self.assertEqual(out_rgba[3], 200)
        except ColorocketError as exc:
            self.assertIn(exc.code, (COLOROCKET_E_CONFIG, COLOROCKET_E_ARG))

    def test_image_namespace(self) -> None:
        w, h = 8, 6
        rgba = _make_sample_rgba(w, h, alpha=128)
        rgb_white = self.sdk.image.rgba_to_rgb_white(rgba, w * h)
        self.assertEqual(len(rgb_white), w * h * 3)

        rgb = _make_sample_rgb(w, h)
        cmyk = self.sdk.image.rgb_to_cmyk_planes(rgb, w, h)
        self.assertEqual((cmyk.width, cmyk.height), (w, h))
        self.assertEqual(len(cmyk.c), w * h)
        self.assertEqual(len(cmyk.k), w * h)

        cmy = self.sdk.image.rgb_to_cmy_planes(rgb, w, h)
        self.assertEqual(len(cmy.y), w * h)

        mono = self.sdk.image.rgb_to_mono_darkness(rgb, w, h)
        self.assertEqual(len(mono), w * h)

        # Vertical line beautify on an isolated 1px black vertical line
        line_rgba = bytearray([255, 255, 255, 255] * (w * h))
        for y in range(h):
            idx = (y * w + 3) * 4
            line_rgba[idx : idx + 4] = b"\x00\x00\x00\xff"
        beautified = self.sdk.image.vertical_line_beautify(line_rgba, w, h)
        self.assertEqual(len(beautified), w * h * 4)

        geom = self.sdk.image.compute_canvas_geometry(
            CanvasGeometryRequest(
                paper_width_mm=210.0,
                paper_height_mm=297.0,
                dpi_x=300,
                dpi_y=300,
                borderless=False,
                nup=2,
            )
        )
        self.assertGreater(geom.page_width_px, 0)
        self.assertGreater(geom.page_height_px, 0)
        self.assertEqual(geom.nup_slots, 2)
        self.assertEqual(len(geom.slot_rects), 2)

        self.assertEqual(self.sdk.image.exif_orientation(b"\x00\x01\x02\x03"), 1)
        rot_rgb, rw, rh = self.sdk.image.apply_orientation(rgb, w, h, 6)
        self.assertEqual((rw, rh), (h, w))
        self.assertEqual(len(rot_rgb), len(rgb))

    def test_halftone_and_codec_roundtrips(self) -> None:
        w, h = 32, 16
        gray = bytes(((x * 13 + y * 29) % 256) for y in range(h) for x in range(w))

        for algo in (
            DitherAlgorithm.THRESHOLD,
            DitherAlgorithm.FLOYD_STEINBERG,
            DitherAlgorithm.VENDOR_MONO_SERPENTINE,
            DitherAlgorithm.BAYER8X8_INKJET,
            DitherAlgorithm.BAYER8X8_SUBLIMATION,
            DitherAlgorithm.TEXT_LINE_ENHANCE,
        ):
            dithered = self.sdk.halftone.dither(algo, gray, w, h, channels=1, threshold=128)
            self.assertEqual(len(dithered), w * h)
            self.assertTrue(all(b in (0, 255) for b in dithered))

        # Strip dithering
        strip_out, carry = self.sdk.halftone.dither_strip(
            DitherAlgorithm.FLOYD_STEINBERG,
            gray,
            w,
            h,
            has_next_row=False,
            channels=1,
            threshold=128,
            row_offset=0,
            carry_err_row=[0] * w,
        )
        self.assertEqual(len(strip_out), w * h)
        self.assertIsNotNone(carry)

        # Pack & unpack bits MSB roundtrip
        binary = self.sdk.halftone.dither(
            DitherAlgorithm.FLOYD_STEINBERG, gray, w, h, channels=1, threshold=128
        )
        plane = self.sdk.halftone.pack_bits_msb(binary, w, h, threshold=128)
        self.assertEqual(plane.rows, h)
        self.assertGreaterEqual(plane.aligned_width, w)
        unpacked = self.sdk.halftone.unpack_bits_msb(plane, w)
        self.assertEqual(unpacked, binary)

        # ITU-T T.82 (JBIG-1) encode/decode roundtrip
        jbig = self.sdk.codec.t82_encode_band(
            plane.packed_bits, plane.aligned_width, plane.rows, options=int(T82Options.DEFAULT)
        )
        self.assertGreater(len(jbig), 0)
        decoded_bits = self.sdk.codec.t82_decode_band(
            jbig, plane.aligned_width, plane.rows, options=int(T82Options.DEFAULT)
        )
        self.assertEqual(decoded_bits, plane.packed_bits)

        # LZO1X compress/decompress roundtrip
        payload = (b"COLOROCKET-V2-LZO1X-ROUNDTRIP-" * 40) + bytes(range(256))
        compressed = self.sdk.codec.lzo1x_compress(payload)
        self.assertGreater(len(compressed), 0)
        self.assertLess(len(compressed), len(payload))
        decompressed = self.sdk.codec.lzo1x_decompress(compressed, len(payload))
        self.assertEqual(decompressed, payload)

    def test_sublimation_namespace(self) -> None:
        w, h = 16, 12
        rgba = _make_sample_rgba(w, h)
        ymc = self.sdk.sublimation.encode_ymc(rgba, w, h)
        self.assertEqual((ymc.width, ymc.height), (w, h))
        self.assertEqual(len(ymc.y), w * h)
        self.assertEqual(len(ymc.m), w * h)
        self.assertEqual(len(ymc.c), w * h)

        gray = bytes((i * 7) % 256 for i in range(w * h))
        k_plane = self.sdk.sublimation.encode_k_plane(gray, w, h)
        self.assertGreater(len(k_plane), 0)

        spec = RibbonPlaneSpec(
            print_side=0,
            width=w,
            height=h,
            ribbon_type=0,
            print_mode=0,
            half_offset=0,
        )
        o_plane = self.sdk.sublimation.encode_o_plane(spec)
        s_plane = self.sdk.sublimation.encode_s_plane(gray, spec)
        w_plane = self.sdk.sublimation.encode_w_plane(gray, spec)
        self.assertGreater(len(o_plane), 0)
        self.assertGreater(len(s_plane), 0)
        self.assertGreater(len(w_plane), 0)

    def test_thermal_namespace_and_preview(self) -> None:
        w, h = 4, 3
        rgb = _make_sample_rgb(w, h)
        opts = ThermalOptions(
            dst_profile=self.profile_path,
            fit_enabled=False,
            sharpen_enabled=False,
            lut_enabled=False,
            thermal=[ThermalConfig(enabled=False) for _ in range(3)],
        )

        with self.sdk.thermal.create_engine(opts, backend=IccBackend.DEFAULT) as engine:
            self.assertIn("640x1024", engine.describe())
            self.assertEqual(engine.out_size(w, h), (w, h))

            res_rgb = engine.run(rgb, w, h)
            self.assertEqual((res_rgb.width, res_rgb.height), (w, h))
            self.assertEqual(len(res_rgb.planes), w * h * 3)

            stride = w * 4 + 8
            rgba = bytearray(h * stride)
            bgra = bytearray(h * stride)
            for y in range(h):
                for x in range(w):
                    s = (y * w + x) * 3
                    d = y * stride + x * 4
                    r, g, b = rgb[s], rgb[s + 1], rgb[s + 2]
                    rgba[d : d + 4] = bytes([r, g, b, 255])
                    bgra[d : d + 4] = bytes([b, g, r, 255])

            res_rgba = engine.run_ex(rgba, w, h, stride=stride, pixel_format=PixelFormat.RGBA8)
            res_bgra = engine.run_ex(bgra, w, h, stride=stride, pixel_format=PixelFormat.BGRA8)
            self.assertEqual(res_rgb.planes, res_rgba.planes)
            self.assertEqual(res_rgb.planes, res_bgra.planes)

            preview = engine.preview(res_rgb)
            self.assertEqual((preview.width, preview.height), (w, h))
            self.assertEqual(len(preview.rgb), w * h * 3)
            self.assertTrue(len(preview.method) > 0)

        # One-shot convert parity
        one_shot = self.sdk.thermal.convert(rgb, w, h, opts)
        self.assertEqual((one_shot.width, one_shot.height), (w, h))
        self.assertEqual(one_shot.planes, res_rgb.planes)

        # In-memory ICC profile parity
        mem_opts = ThermalOptions(
            dst_profile="",
            fit_enabled=False,
            sharpen_enabled=False,
            lut_enabled=False,
            thermal=[ThermalConfig(enabled=False) for _ in range(3)],
        )
        with self.sdk.thermal.create_engine(mem_opts, dst_icc=self.profile_bytes) as e_mem:
            res_mem = e_mem.run(rgb, w, h)
            self.assertEqual(res_mem.planes, res_rgb.planes)

    def test_error_handling(self) -> None:
        bad_opts = ThermalOptions(dst_profile="nonexistent_profile_12345.icm")
        with self.assertRaises(ColorocketError) as ctx:
            self.sdk.thermal.create_engine(bad_opts)
        self.assertEqual(ctx.exception.code, COLOROCKET_E_CONFIG)

        bad_order = ThermalOptions(dst_profile=self.profile_path, channel_order=(0, 0, 2))
        with self.assertRaises(ColorocketError) as ctx2:
            self.sdk.thermal.create_engine(bad_order)
        self.assertEqual(ctx2.exception.code, COLOROCKET_E_ARG)


class ColorocketResolverTests(unittest.TestCase):
    def test_registry_resolution(self) -> None:
        self.assertEqual(
            resolve_registry("https://mirror.example.com/dl/"), "https://mirror.example.com/dl"
        )
        old = os.environ.get("COLOROCKET_REGISTRY")
        try:
            os.environ["COLOROCKET_REGISTRY"] = "https://env.example.com/releases/"
            self.assertEqual(resolve_registry(), "https://env.example.com/releases")
            del os.environ["COLOROCKET_REGISTRY"]
            self.assertEqual(resolve_registry(), DEFAULT_REGISTRY)
        finally:
            if old is not None:
                os.environ["COLOROCKET_REGISTRY"] = old
            else:
                os.environ.pop("COLOROCKET_REGISTRY", None)

    def test_mock_http_registry_download_verify_and_cache(self) -> None:
        lib_filename = platform_lib_names()[0]
        fake_lib_payload = b"\x7fELF-mock-colorocket-v2-binary-payload"
        resolver_probe = ColorocketResolver(version="9.9.9", variant="moxcms")
        archive_name = resolver_probe.archive_name()

        buf = io.BytesIO()
        with tarfile.open(fileobj=buf, mode="w:gz") as tf:
            info = tarfile.TarInfo(name=f"lib/{lib_filename}")
            info.size = len(fake_lib_payload)
            tf.addfile(info, io.BytesIO(fake_lib_payload))
        archive_bytes = buf.getvalue()
        good_sha = hashlib.sha256(archive_bytes).hexdigest()

        requests_seen = []
        serve_bad_sha = [False]

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:  # noqa: N802
                requests_seen.append(self.path)
                if self.path == f"/v9.9.9/{archive_name}":
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(archive_bytes)))
                    self.end_headers()
                    self.wfile.write(archive_bytes)
                elif self.path == "/v9.9.9/SHA256SUMS":
                    digest = ("0" * 64) if serve_bad_sha[0] else good_sha
                    body = f"{digest}  {archive_name}\n".encode("utf-8")
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                else:
                    self.send_response(404)
                    self.end_headers()

            def log_message(self, format: str, *args: object) -> None:
                return

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()

        try:
            registry_url = f"http://127.0.0.1:{port}"
            with tempfile.TemporaryDirectory() as cache_tmp:
                resolver = ColorocketResolver(
                    version="9.9.9",
                    variant="moxcms",
                    registry=registry_url,
                    cache_dir=cache_tmp,
                    verify_sha256=True,
                )
                lib_path = resolver.ensure_library(ignore_env_overrides=True)
                self.assertTrue(lib_path.is_file())
                self.assertEqual(lib_path.read_bytes(), fake_lib_payload)
                self.assertEqual(len(requests_seen), 2)

                lib_path2 = resolver.ensure_library(ignore_env_overrides=True)
                self.assertEqual(lib_path2, lib_path)
                self.assertEqual(len(requests_seen), 2)

            serve_bad_sha[0] = True
            with tempfile.TemporaryDirectory() as cache_tmp2:
                bad_resolver = ColorocketResolver(
                    version="9.9.9",
                    variant="moxcms",
                    registry=registry_url,
                    cache_dir=cache_tmp2,
                    verify_sha256=True,
                )
                with self.assertRaises(ValueError) as ctx:
                    bad_resolver.ensure_library(ignore_env_overrides=True)
                self.assertIn("SHA-256 mismatch", str(ctx.exception))
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main()
