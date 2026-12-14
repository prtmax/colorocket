use std::io::{Read, Write};
use std::net::TcpListener;
use std::path::PathBuf;
use std::thread;

use colorocket::{
    CanvasGeometryRequest, CmyPlanes, Colorocket, Config, DitherAlgorithm, Error, IccBackend,
    PixelFormat, Registry, RibbonPlaneSpec, StatusCode, T82Options,
};
use flate2::write::GzEncoder;
use flate2::Compression;
use sha2::{Digest, Sha256};

fn open_sdk() -> Colorocket {
    Colorocket::open(Config::default()).expect("failed to open libcolorocket (set COLOROCKET_LIB_PATH)")
}

fn find_test_icc_profile() -> Option<(PathBuf, Vec<u8>)> {
    let candidates = [
        std::env::var("COLOROCKET_TEST_PROFILE").ok().map(PathBuf::from),
        std::env::var("COLOROCKET_TEST_ICC").ok().map(PathBuf::from),
    ];
    for path in candidates.into_iter().flatten() {
        if let Ok(bytes) = std::fs::read(&path) {
            return Some((path, bytes));
        }
    }
    None
}

/// Build a minimal valid JPEG containing an EXIF APP1 segment with the given orientation tag (1..=8).
fn make_jpeg_with_exif_orientation(orientation: u16) -> Vec<u8> {
    // TIFF header (big-endian "MM", 0x002A, IFD0 offset 8)
    // IFD0: 1 entry -> tag 0x0112 (Orientation), type 3 (SHORT), count 1, value = orientation
    let mut tiff = Vec::new();
    tiff.extend_from_slice(b"MM");
    tiff.extend_from_slice(&0x002Au16.to_be_bytes());
    tiff.extend_from_slice(&8u32.to_be_bytes());
    // 1 IFD entry
    tiff.extend_from_slice(&1u16.to_be_bytes());
    tiff.extend_from_slice(&0x0112u16.to_be_bytes()); // Orientation tag
    tiff.extend_from_slice(&3u16.to_be_bytes()); // SHORT
    tiff.extend_from_slice(&1u32.to_be_bytes()); // count = 1
    tiff.extend_from_slice(&orientation.to_be_bytes());
    tiff.extend_from_slice(&0u16.to_be_bytes()); // padding
    tiff.extend_from_slice(&0u32.to_be_bytes()); // next IFD offset = 0

    let mut payload = Vec::new();
    payload.extend_from_slice(b"Exif\0\0");
    payload.extend_from_slice(&tiff);

    let seg_len = (payload.len() + 2) as u16;
    let mut jpeg = Vec::new();
    jpeg.extend_from_slice(&[0xFF, 0xD8]); // SOI
    jpeg.extend_from_slice(&[0xFF, 0xE1]); // APP1
    jpeg.extend_from_slice(&seg_len.to_be_bytes());
    jpeg.extend_from_slice(&payload);
    jpeg.extend_from_slice(&[0xFF, 0xD9]); // EOI
    jpeg
}

#[test]
fn test_core_metadata() {
    let sdk = open_sdk();
    assert_eq!(sdk.version(), "2.0.3");
    let dir = sdk.module_dir().expect("module_dir should succeed");
    assert!(!dir.is_empty(), "module_dir should be non-empty");
    assert_eq!(sdk.last_error_code(), Some(StatusCode::Ok));
    let _ = sdk.last_error();
}

#[test]
fn test_color_namespace() {
    let sdk = open_sdk();
    let color = sdk.color();

    // Reverse CMY -> sRGB preview with no ICC profile (falls back to 1-CMY).
    let cmy = CmyPlanes {
        c: vec![0, 255, 0, 128],
        m: vec![0, 0, 255, 64],
        y: vec![0, 0, 0, 32],
        width: 2,
        height: 2,
    };
    let preview = color
        .cmy_to_srgb_preview(None, &cmy, IccBackend::Default)
        .expect("cmy_to_srgb_preview fallback should succeed");
    assert_eq!(preview.width, 2);
    assert_eq!(preview.height, 2);
    assert_eq!(preview.rgb.len(), 12);
    assert_eq!(preview.method, "1-CMY");
    // Pixel 0: CMY(0,0,0) -> RGB(255,255,255)
    assert_eq!(&preview.rgb[0..3], &[255, 255, 255]);
    // Pixel 1: CMY(255,0,0) -> RGB(0,255,255)
    assert_eq!(&preview.rgb[3..6], &[0, 255, 255]);
    // Pixel 2: CMY(0,255,0) -> RGB(255,0,255)
    assert_eq!(&preview.rgb[6..9], &[255, 0, 255]);

    // Probing invalid ICC bytes should return an ABI Config/Arg error cleanly.
    let err = color
        .probe_profile(b"not-a-valid-icc-profile", IccBackend::Default)
        .expect_err("invalid ICC profile should fail");
    assert!(matches!(err, Error::Abi { .. }));

    // If a real CMY device ICC profile is available, exercise probe_profile + ICC reverse preview.
    if let Some((_path, icc_bytes)) = find_test_icc_profile() {
        let info = color
            .probe_profile(&icc_bytes, IccBackend::Default)
            .expect("probe_profile should succeed on valid ICC");
        assert!(!info.colorspace.is_empty());
        assert!(info.channels >= 3);

        let icc_preview = color
            .cmy_to_srgb_preview(Some(&icc_bytes), &cmy, IccBackend::Default)
            .expect("cmy_to_srgb_preview with ICC should succeed");
        assert_eq!(icc_preview.rgb.len(), 12);
        assert!(!icc_preview.method.is_empty());
    }
}

#[test]
fn test_image_namespace() {
    let sdk = open_sdk();
    let img = sdk.image();

    // 1. RGBA -> RGB composited onto white
    let rgba = vec![
        0, 0, 0, 0, // fully transparent -> white (255,255,255)
        255, 0, 0, 255, // opaque red -> (255,0,0)
        0, 0, 0, 128, // ~50% black on white -> mid gray
    ];
    let rgb = img
        .rgba_to_rgb_white(&rgba, 3)
        .expect("rgba_to_rgb_white should succeed");
    assert_eq!(&rgb[0..3], &[255, 255, 255]);
    assert_eq!(&rgb[3..6], &[255, 0, 0]);
    assert!(rgb[6] > 100 && rgb[6] < 150);

    // 2. RGB -> CMYK planes
    let sample_rgb = vec![
        255, 255, 255, // white
        0, 0, 0, // black
        255, 0, 0, // red
        0, 255, 0, // green
    ];
    let cmyk = img
        .rgb_to_cmyk_planes(&sample_rgb, 2, 2)
        .expect("rgb_to_cmyk_planes should succeed");
    assert_eq!(cmyk.c.len(), 4);
    assert_eq!(cmyk.k[0], 0); // white has K=0
    assert_eq!(cmyk.k[1], 255); // black has K=255

    // 3. RGB -> CMY planes
    let cmy = img
        .rgb_to_cmy_planes(&sample_rgb, 2, 2)
        .expect("rgb_to_cmy_planes should succeed");
    assert_eq!((cmy.c[0], cmy.m[0], cmy.y[0]), (0, 0, 0));
    assert_eq!((cmy.c[1], cmy.m[1], cmy.y[1]), (255, 255, 255));
    assert_eq!(cmy.c[2], 0);
    assert_eq!(cmy.m[2], 255);
    assert!(cmy.y[2] > 0);

    // 4. RGB -> Mono darkness
    let mono = img
        .rgb_to_mono_darkness(&sample_rgb, 2, 2)
        .expect("rgb_to_mono_darkness should succeed");
    assert_eq!(mono[0], 0); // white -> darkness 0
    assert_eq!(mono[1], 255); // black -> darkness 255

    // 5. Vertical line beautify
    let mut line_rgba = vec![255u8; 8 * 4 * 4];
    for y in 0..4 {
        let idx = (y * 8 + 3) * 4;
        line_rgba[idx..idx + 4].copy_from_slice(&[0, 0, 0, 255]);
    }
    let beautified = img
        .vertical_line_beautify(&line_rgba, 8, 4)
        .expect("vertical_line_beautify should succeed");
    assert_eq!(beautified.len(), line_rgba.len());

    // 6. Canvas geometry (A4 at 300 DPI, 2-up)
    let geom = img
        .compute_canvas_geometry(&CanvasGeometryRequest {
            paper_width_mm: 210.0,
            paper_height_mm: 297.0,
            dpi_x: 300,
            dpi_y: 300,
            borderless: false,
            nup: 2,
            src_width: 0,
            src_height: 0,
            round_page_dims: true,
        })
        .expect("compute_canvas_geometry should succeed");
    assert!(geom.page_width_px > 2400 && geom.page_width_px < 2600);
    assert!(geom.page_height_px > 3400 && geom.page_height_px < 3600);
    assert_eq!(geom.nup_slots, 2);
    assert_eq!(geom.slot_rects.len(), 2);

    // 7. EXIF orientation extraction + apply_orientation
    let jpeg = make_jpeg_with_exif_orientation(6);
    let orient = img
        .exif_orientation(&jpeg)
        .expect("exif_orientation should succeed");
    assert_eq!(orient, 6);

    let rect_rgb: Vec<u8> = (0..(4 * 2 * 3)).map(|i| (i * 11 % 256) as u8).collect();
    let rotated = img
        .apply_orientation(&rect_rgb, 4, 2, 6)
        .expect("apply_orientation(6) should succeed");
    // Orientation 6 is 90° CW: 4x2 -> 2x4
    assert_eq!(rotated.width, 2);
    assert_eq!(rotated.height, 4);
    assert_eq!(rotated.data.len(), rect_rgb.len());
}

#[test]
fn test_halftone_and_codec_namespaces() {
    let sdk = open_sdk();
    let halftone = sdk.halftone();
    let codec = sdk.codec();

    let width = 32u32;
    let height = 16u32;
    let mut gray = vec![0u8; (width * height) as usize];
    for y in 0..height {
        for x in 0..width {
            gray[(y * width + x) as usize] = ((x * 8 + y * 4) % 256) as u8;
        }
    }

    // 1. Full-image dithering across multiple algorithms
    for algo in [
        DitherAlgorithm::Threshold,
        DitherAlgorithm::FloydSteinberg,
        DitherAlgorithm::Bayer8x8Inkjet,
        DitherAlgorithm::Bayer8x8Sublimation,
        DitherAlgorithm::TextLineEnhance,
    ] {
        let dithered = halftone
            .dither(algo, &gray, width, height, 1, 128)
            .expect("dither should succeed");
        assert_eq!(dithered.len(), gray.len());
        assert!(dithered.iter().all(|&v| v == 0 || v == 255));
    }

    // 2. Streaming strip dithering (2 strips of 8 rows with error carry)
    let mut carry = vec![0i32; width as usize];
    let strip1 = halftone
        .dither_strip(
            DitherAlgorithm::FloydSteinberg,
            &gray[..(9 * width as usize)],
            width,
            8,
            true,
            1,
            128,
            0,
            Some(&mut carry),
        )
        .expect("strip 1 should succeed");
    assert_eq!(strip1.len(), 9 * width as usize);

    let strip2 = halftone
        .dither_strip(
            DitherAlgorithm::FloydSteinberg,
            &gray[(8 * width as usize)..],
            width,
            8,
            false,
            1,
            128,
            8,
            Some(&mut carry),
        )
        .expect("strip 2 should succeed");
    assert_eq!(strip2.len(), 8 * width as usize);

    // 3. Pack / unpack 1-bit MSB roundtrip
    let binary = halftone
        .dither(DitherAlgorithm::FloydSteinberg, &gray, width, height, 1, 128)
        .expect("dither for packing");
    let packed = halftone
        .pack_bits_msb(&binary, width, height, 128)
        .expect("pack_bits_msb should succeed");
    assert_eq!(packed.rows, height);
    assert!(packed.stride * 8 >= width);
    assert!(packed.dot_count > 0);

    let unpacked = halftone
        .unpack_bits_msb(&packed, width)
        .expect("unpack_bits_msb should succeed");
    assert_eq!(unpacked, binary);

    // 4. ITU-T T.82 (JBIG-1) encode/decode roundtrip
    let encoded_jbig = codec
        .t82_encode_band(
            &packed.packed_bits,
            packed.aligned_width,
            packed.rows,
            T82Options::DEFAULT,
        )
        .expect("t82_encode_band should succeed");
    assert!(!encoded_jbig.is_empty());

    let decoded_packed = codec
        .t82_decode_band(
            &encoded_jbig,
            packed.aligned_width,
            packed.rows,
            T82Options::DEFAULT,
        )
        .expect("t82_decode_band should succeed");
    assert_eq!(decoded_packed, packed.packed_bits);

    // 5. LZO1X compress/decompress roundtrip
    let payload: Vec<u8> = (0..4096)
        .map(|i| if i % 16 < 12 { 0xAA } else { (i % 251) as u8 })
        .collect();
    let compressed = codec
        .lzo1x_compress(&payload)
        .expect("lzo1x_compress should succeed");
    assert!(compressed.len() < payload.len());
    let decompressed = codec
        .lzo1x_decompress(&compressed, payload.len())
        .expect("lzo1x_decompress should succeed");
    assert_eq!(decompressed, payload);
}

#[test]
fn test_sublimation_namespace() {
    let sdk = open_sdk();
    let sub = sdk.sublimation();

    let width = 16u32;
    let height = 12u32;
    let mut rgba = vec![0u8; (width * height * 4) as usize];
    for (i, chunk) in rgba.chunks_exact_mut(4).enumerate() {
        chunk[0] = (i * 5 % 256) as u8;
        chunk[1] = (i * 7 % 256) as u8;
        chunk[2] = (i * 11 % 256) as u8;
        chunk[3] = 255;
    }

    let ymc = sub
        .encode_ymc(&rgba, width, height)
        .expect("encode_ymc should succeed");
    assert_eq!(ymc.width, width);
    assert_eq!(ymc.height, height);
    assert_eq!(ymc.y.len(), (width * height) as usize);
    assert_eq!(ymc.m.len(), (width * height) as usize);
    assert_eq!(ymc.c.len(), (width * height) as usize);

    let gray: Vec<u8> = (0..(width * height) as usize)
        .map(|i| if i % 3 == 0 { 0 } else { 255 })
        .collect();
    let k_plane = sub
        .encode_k_plane(&gray, width, height)
        .expect("encode_k_plane should succeed");
    assert!(!k_plane.is_empty());

    let spec = RibbonPlaneSpec {
        print_side: 0,
        width,
        height,
        ribbon_type: 0,
        print_mode: 0,
        half_offset: 0,
    };
    let o_plane = sub
        .encode_o_plane(&spec)
        .expect("encode_o_plane should succeed");
    assert!(!o_plane.is_empty());

    let s_plane = sub
        .encode_s_plane(&gray, &spec)
        .expect("encode_s_plane should succeed");
    assert!(!s_plane.is_empty());

    let w_plane = sub
        .encode_w_plane(&gray, &spec)
        .expect("encode_w_plane should succeed");
    assert!(!w_plane.is_empty());
}

#[test]
fn test_thermal_namespace() {
    let sdk = open_sdk();
    let thermal = sdk.thermal();

    let mut opt = thermal.default_options();
    let opt_ex = thermal.default_options_ex();
    assert_eq!(opt.frame_width, opt_ex.frame_width);
    assert_eq!(opt.frame_height, opt_ex.frame_height);

    let Some((icc_path, icc_bytes)) = find_test_icc_profile() else {
        eprintln!("skipping thermal engine test: cmy_device.icm not found");
        return;
    };

    // Disable fit/rotation for a deterministic 8x6 test; point dst_profile at the test ICC.
    opt.fit_enabled = false;
    opt.rotate_landscape = false;
    opt.src_profile = None;
    opt.dst_profile = Some(icc_path.to_string_lossy().into_owned());

    let width = 8u32;
    let height = 6u32;
    let mut rgb = vec![0u8; (width * height * 3) as usize];
    for (i, px) in rgb.chunks_exact_mut(3).enumerate() {
        px[0] = ((i * 17) % 256) as u8;
        px[1] = ((i * 29) % 256) as u8;
        px[2] = ((i * 43) % 256) as u8;
    }

    // 1. Engine lifecycle: create -> describe -> out_size -> run -> notes -> preview
    let mut engine = thermal
        .create_engine(&opt)
        .expect("create_engine should succeed");
    let desc = engine.describe();
    assert!(!desc.is_empty());
    let (ow, oh) = engine
        .out_size(width, height)
        .expect("out_size should succeed");
    assert_eq!((ow, oh), (width, height));

    let res = engine
        .run(&rgb, width, height)
        .expect("thermal run should succeed");
    assert_eq!((res.width, res.height), (width, height));
    assert_eq!(res.planes.len(), (width * height * 3) as usize);
    assert_eq!(res.plane(0).unwrap().len(), (width * height) as usize);
    assert_eq!(res.plane(2).unwrap().len(), (width * height) as usize);
    assert!(res.plane(3).is_none());
    let _ = engine.notes();

    let preview = engine
        .preview(&res.planes, res.width, res.height)
        .expect("thermal preview should succeed");
    assert_eq!(preview.width, width);
    assert_eq!(preview.height, height);
    assert_eq!(preview.rgb.len(), (width * height * 3) as usize);
    assert!(!preview.method.is_empty());

    // 2. run_ex with RGBA8
    let mut rgba = Vec::with_capacity((width * height * 4) as usize);
    for px in rgb.chunks_exact(3) {
        rgba.extend_from_slice(&[px[0], px[1], px[2], 255]);
    }
    let res_ex = engine
        .run_ex(&rgba, width, height, 0, PixelFormat::Rgba8)
        .expect("thermal run_ex(RGBA8) should succeed");
    assert_eq!(res_ex.planes, res.planes);

    // 3. create_engine_ex & create_engine_with_backend using in-memory ICC bytes
    let mut mem_opt = opt.clone();
    mem_opt.dst_profile = None;
    let mut engine_ex = thermal
        .create_engine_ex(&mem_opt, None, Some(&icc_bytes))
        .expect("create_engine_ex should succeed");
    let res2 = engine_ex
        .run(&rgb, width, height)
        .expect("engine_ex run should succeed");
    assert_eq!(res2.planes, res.planes);

    let mut engine_backend = thermal
        .create_engine_with_backend(&mem_opt, None, Some(&icc_bytes), IccBackend::Default)
        .expect("create_engine_with_backend should succeed");
    let res3 = engine_backend
        .run(&rgb, width, height)
        .expect("engine_backend run should succeed");
    assert_eq!(res3.planes, res.planes);

    // 4. One-shot thermal::convert
    let res_oneshot = thermal
        .convert(&opt, &rgb, width, height)
        .expect("thermal convert should succeed");
    assert_eq!(res_oneshot.planes, res.planes);
}

#[test]
fn test_mock_http_registry_download_and_sha256_verification() {
    let lib_path = PathBuf::from(
        std::env::var("COLOROCKET_LIB_PATH")
            .expect("COLOROCKET_LIB_PATH must be set for registry test"),
    );
    let lib_bytes = std::fs::read(&lib_path).expect("failed to read libcolorocket binary");

    let (_, _, _, lib_name) = Registry::platform_info();
    let artifact_name =
        Registry::artifact_name("2.0.3", "moxcms").expect("artifact_name should succeed");

    // Package the real shared library into a `.tar.gz` archive in memory.
    let mut archive_bytes = Vec::new();
    {
        let enc = GzEncoder::new(&mut archive_bytes, Compression::fast());
        let mut tar_builder = tar::Builder::new(enc);
        let mut header = tar::Header::new_gnu();
        header.set_size(lib_bytes.len() as u64);
        header.set_mode(0o755);
        header.set_cksum();
        tar_builder
            .append_data(&mut header, format!("lib/{lib_name}"), &lib_bytes[..])
            .expect("append tar entry");
        tar_builder
            .into_inner()
            .expect("finish tar")
            .finish()
            .expect("finish gzip");
    }

    let digest = Sha256::digest(&archive_bytes);
    let mut sha_hex = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write as _;
        let _ = write!(&mut sha_hex, "{b:02x}");
    }
    let valid_sums = format!("{sha_hex}  {artifact_name}\n").into_bytes();
    let bad_artifact_name =
        Registry::artifact_name("2.0.3-bad", "moxcms").expect("bad artifact_name should succeed");
    let bad_sums = format!("{}  {bad_artifact_name}\n", "0".repeat(64)).into_bytes();

    // Start a mock HTTP server using std::net::TcpListener.
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock registry");
    let addr = listener.local_addr().expect("local_addr");

    let expected_archive_path = format!("/v2.0.3/{artifact_name}");
    let expected_sums_path = "/v2.0.3/SHA256SUMS".to_owned();
    let bad_archive_path = format!("/v2.0.3-bad/{bad_artifact_name}");
    let bad_sums_path = "/v2.0.3-bad/SHA256SUMS".to_owned();

    let server_archive = archive_bytes.clone();
    let server_handle = thread::spawn(move || {
        // Serve 4 requests: valid (archive + SHA256SUMS) + bad (archive + SHA256SUMS).
        for _ in 0..4 {
            let (mut stream, _) = listener.accept().expect("accept");
            let mut req_buf = [0u8; 4096];
            let n = stream.read(&mut req_buf).unwrap_or(0);
            let req = String::from_utf8_lossy(&req_buf[..n]);
            let path = req
                .lines()
                .next()
                .and_then(|line| line.split_whitespace().nth(1))
                .unwrap_or("");

            let (status, body): (&str, &[u8]) = if path == expected_archive_path {
                ("200 OK", &server_archive)
            } else if path == expected_sums_path {
                ("200 OK", &valid_sums)
            } else if path == bad_archive_path {
                ("200 OK", &server_archive)
            } else if path == bad_sums_path {
                ("200 OK", &bad_sums)
            } else {
                ("404 Not Found", b"not found")
            };

            let header = format!(
                "HTTP/1.1 {status}\r\nContent-Length: {}\r\nConnection: close\r\n\r\n",
                body.len()
            );
            stream.write_all(header.as_bytes()).expect("write header");
            stream.write_all(body).expect("write body");
            stream.flush().expect("flush");
        }
    });

    let base_url = format!("http://{addr}");
    let temp_cache =
        std::env::temp_dir().join(format!("colorocket-rust-sdk-test-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&temp_cache);

    // 1. Valid download + SHA-256 verification + extraction + dynamic loading
    let cached_path =
        Registry::ensure_library("2.0.3", "moxcms", Some(&base_url), Some(&temp_cache))
            .expect("Registry::ensure_library should succeed");
    assert!(cached_path.is_file());

    let loaded = Colorocket::open(Config {
        lib_path: Some(cached_path.clone()),
        ..Default::default()
    })
    .expect("should load downloaded libcolorocket");
    assert_eq!(loaded.version(), "2.0.3");

    // 2. Second call hits cache (no extra HTTP requests)
    let cached_again =
        Registry::ensure_library("2.0.3", "moxcms", Some(&base_url), Some(&temp_cache))
            .expect("cached lookup should succeed");
    assert_eq!(cached_again, cached_path);

    // 3. Tampered SHA256SUMS must fail verification
    let mismatch = Registry::ensure_library(
        "2.0.3-bad",
        "moxcms",
        Some(&base_url),
        Some(&temp_cache),
    );
    match mismatch {
        Err(Error::Registry(msg)) => {
            assert!(
                msg.contains("SHA-256 mismatch"),
                "unexpected error message: {msg}"
            );
        }
        other => panic!("expected SHA-256 mismatch error, got {other:?}"),
    }

    server_handle.join().expect("server thread panicked");
    let _ = std::fs::remove_dir_all(&temp_cache);
}
