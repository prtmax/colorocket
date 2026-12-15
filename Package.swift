// swift-tools-version: 5.9
import Foundation
import PackageDescription

let environment = ProcessInfo.processInfo.environment
let defaultNativeVersion = "2.0.3"
let defaultRegistry = "https://github.com/prtmax/colorocket/releases/download"
let registryBase = (environment["COLOROCKET_REGISTRY"] ?? defaultRegistry)
    .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

let variant = (environment["COLOROCKET_VARIANT"] ?? "moxcms")
    .trimmingCharacters(in: .whitespacesAndNewlines)
    .lowercased()

let selectedBinaryName: String = {
    switch variant {
    case "", "moxcms":
        return "Colorocket"
    case "lcms2":
        return "Colorocket-lcms2"
    case "dual":
        return "Colorocket-dual"
    default:
        fatalError("Unsupported COLOROCKET_VARIANT '\(variant)'. Expected moxcms, lcms2, or dual.")
    }
}()

let localLibDir = environment["COLOROCKET_LIB_DIR"]
let localXCFrameworkPath = environment["COLOROCKET_XCFRAMEWORK_PATH"]
let useLocalLibDir = localLibDir != nil && !localLibDir!.isEmpty

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let atRepositoryRoot = FileManager.default.fileExists(atPath: root.appendingPathComponent("swift/Sources").path)
let sdkPath = atRepositoryRoot ? "swift/" : ""
let repoPath = atRepositoryRoot ? "" : "../"

let releaseTargets: [Target] = [
    // BEGIN COLOROCKET NATIVE HASHES
    .binaryTarget(
        name: "Colorocket",
        url: "https://github.com/prtmax/colorocket/releases/download/v2.0.4/Colorocket.xcframework.zip",
        checksum: "a913f5397f3a69e29249007678e540a0c6ac28eae5d292a714161baa0fec264e"
    ),
    .binaryTarget(
        name: "Colorocket-lcms2",
        url: "https://github.com/prtmax/colorocket/releases/download/v2.0.4/Colorocket-lcms2.xcframework.zip",
        checksum: "1cbe97d4915524fb72934985fd38ebea64954994c0d80c4cae293ab995ec9d83"
    ),
    .binaryTarget(
        name: "Colorocket-dual",
        url: "https://github.com/prtmax/colorocket/releases/download/v2.0.4/Colorocket-dual.xcframework.zip",
        checksum: "22c16f8115489974d186642b1301c97a85711ead0a8c5b85dfdaed072560aa90"
    ),
    // END COLOROCKET NATIVE HASHES
]

func binary(_ name: String, pins: [Target]) -> Target {
    let node = "ColorocketNative"
    if let xcPath = localXCFrameworkPath, !xcPath.isEmpty {
        return .binaryTarget(name: node, path: xcPath)
    }
    guard let pin = pins.first(where: { $0.name == name }),
          let source = pin.url.flatMap(URL.init(string:)),
          let checksum = pin.checksum else {
        // Pre-release fallback for local CI checkouts with a staged XCFramework.
        return .binaryTarget(name: node, path: repoPath + "dist/" + name + ".xcframework")
    }
    let tag = environment["COLOROCKET_NATIVE_VERSION"].flatMap { raw -> String? in
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.hasPrefix("v") ? trimmed : "v\(trimmed)"
    } ?? source.deletingLastPathComponent().lastPathComponent
    let file = source.lastPathComponent
    let rewrittenURL = "\(registryBase)/\(tag)/\(file)"
    return .binaryTarget(name: node, url: rewrittenURL, checksum: checksum)
}

func makeTargets() -> [Target] {
    var linkerSettings: [LinkerSetting] = []
    var bridgeDeps: [Target.Dependency] = []

    if useLocalLibDir, let libDir = localLibDir {
        linkerSettings += [
            .unsafeFlags(["-L", libDir, "-Xlinker", "-rpath", "-Xlinker", libDir]),
            .linkedLibrary("colorocket")
        ]
    } else {
        bridgeDeps = [.target(name: "ColorocketNative")]
    }

    return [
        .target(
            name: "CColorocket",
            dependencies: bridgeDeps,
            path: sdkPath + "Sources/CColorocket",
            cSettings: [
                .headerSearchPath("../../../c/include")
            ],
            linkerSettings: linkerSettings
        ),
        .target(
            name: "Colorocket",
            dependencies: [.target(name: "CColorocket")],
            path: sdkPath + "Sources/Colorocket"
        ),
        .testTarget(
            name: "ColorocketTests",
            dependencies: [.target(name: "Colorocket"), .target(name: "CColorocket")],
            path: sdkPath + "Tests/ColorocketTests"
        )
    ]
}

let package = Package(
    name: "Colorocket",
    platforms: [.macOS(.v10_15), .iOS(.v13)],
    products: [
        .library(name: "Colorocket", targets: ["Colorocket"])
    ],
    targets: (useLocalLibDir ? [] : [binary(selectedBinaryName, pins: releaseTargets)]) + makeTargets()
)
