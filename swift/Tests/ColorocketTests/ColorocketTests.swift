import Colorocket
import XCTest

final class ColorocketTests: XCTestCase {
    func testVersionAndDefaultOptions() {
        XCTAssertFalse(Colorocket.version().isEmpty)
        let opts = ThermalOptions()
        XCTAssertEqual(opts.frameWidth, 640)
        XCTAssertEqual(opts.frameHeight, 1024)
        XCTAssertTrue(opts.fitEnabled)
        XCTAssertEqual(opts.channelOrder.0, 2)
        XCTAssertEqual(opts.channelOrder.1, 1)
        XCTAssertEqual(opts.channelOrder.2, 0)
    }

    func testImageNamespace() throws {
        let sdk = Colorocket.shared

        let rgba = Data([255, 0, 0, 255, 0, 255, 0, 128])
        let rgb = try sdk.image.rgbaToRgbWhite(rgbaIn: rgba, pixelCount: 2)
        XCTAssertEqual(rgb.count, 6)

        let cmyk = try sdk.image.rgbToCmykPlanes(rgbIn: rgb, width: 2, height: 1)
        XCTAssertEqual(cmyk.c.count, 2)
        XCTAssertEqual(cmyk.k.count, 2)

        let cmy = try sdk.image.rgbToCmyPlanes(rgbIn: rgb, width: 2, height: 1)
        XCTAssertEqual(cmy.y.count, 2)

        let mono = try sdk.image.rgbToMonoDarkness(rgbIn: rgb, width: 2, height: 1)
        XCTAssertEqual(mono.count, 2)

        let geom = try sdk.image.computeCanvasGeometry(
            CanvasGeometryRequest(paperWidthMm: 100, paperHeightMm: 150, dpiX: 300, dpiY: 300)
        )
        XCTAssertGreaterThan(geom.pageWidthPx, 0)
        XCTAssertEqual(geom.slotRects.count, Int(geom.nupSlots))

        let grid = Data([
            1, 2, 3,   4, 5, 6,   7, 8, 9,
            10, 11, 12, 13, 14, 15, 16, 17, 18
        ])
        let rotated = try sdk.image.applyOrientation(rgb: grid, width: 3, height: 2, orientation: 6)
        XCTAssertEqual(rotated.width, 2)
        XCTAssertEqual(rotated.height, 3)
        XCTAssertEqual(rotated.data.count, grid.count)
    }

    func testHalftoneAndCodecRoundtrip() throws {
        let sdk = Colorocket.shared
        let gray = Data([0, 64, 128, 192, 255, 255, 0, 0, 128, 255, 0, 255, 64, 192, 0, 255])
        let dithered = try sdk.halftone.dither(
            algo: .floydSteinberg,
            bufIn: gray,
            width: 8,
            height: 2,
            channels: 1,
            threshold: 128
        )
        XCTAssertEqual(dithered.count, gray.count)

        let packed = try sdk.halftone.packBitsMsb(channelIn: dithered, width: 8, rows: 2, threshold: 128)
        let unpacked = try sdk.halftone.unpackBitsMsb(plane: packed, width: 8)
        XCTAssertEqual(unpacked, dithered)

        let jbig = try sdk.codec.t82EncodeBand(
            packedBits: packed.packedBits,
            alignedWidth: packed.alignedWidth,
            rows: packed.rows,
            options: .default
        )
        let decoded = try sdk.codec.t82DecodeBand(
            jbigPayload: jbig,
            alignedWidth: packed.alignedWidth,
            rows: packed.rows,
            options: .default
        )
        XCTAssertEqual(decoded, packed.packedBits)

        let compressed = try sdk.codec.lzo1xCompress(input: gray)
        let decompressed = try sdk.codec.lzo1xDecompress(input: compressed, expectedLen: gray.count)
        XCTAssertEqual(decompressed, gray)
    }

    func testEndToEndThermalWithProfileIfConfigured() throws {
        guard let profilePath = ProcessInfo.processInfo.environment["COLOROCKET_TEST_PROFILE"],
              !profilePath.isEmpty else {
            throw XCTSkip("Set COLOROCKET_TEST_PROFILE to run end-to-end ICC conversion test.")
        }
        var opts = ThermalOptions()
        opts.dstProfile = profilePath
        opts.fitEnabled = false
        opts.sharpenEnabled = false
        opts.lutEnabled = false
        opts.thermal.0.enabled = false
        opts.thermal.1.enabled = false
        opts.thermal.2.enabled = false

        let engine = try Colorocket.shared.thermal.createEngine(options: opts, backend: .default)
        defer { engine.close() }
        let rgb = Data([10, 20, 30, 200, 150, 100, 255, 255, 255, 0, 0, 0])
        let result = try engine.run(rgb: rgb, width: 2, height: 2)
        XCTAssertEqual(result.width, 2)
        XCTAssertEqual(result.height, 2)
        XCTAssertEqual(result.planes.count, 12)

        let preview = try engine.preview(result)
        XCTAssertEqual(preview.rgb.count, 12)
    }
}
