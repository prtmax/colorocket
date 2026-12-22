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
        url: "https://github.com/prtmax/colorocket/releases/download/v2.2.0/Colorocket.xcframework.zip",
        checksum: "b8592ed24c92c500280b19fff16e5df200f9304766cae3ce9e6374a1ee05a367"
    ),
    .binaryTarget(
        name: "Colorocket-lcms2",
        url: "https://github.com/prtmax/colorocket/releases/download/v2.2.0/Colorocket-lcms2.xcframework.zip",
        checksum: "35a33c818a93f8cdf1dce18af696b303ef307746c9124f9fc168a74b549b2723"
    ),
    .binaryTarget(
        name: "Colorocket-dual",
        url: "https://github.com/prtmax/colorocket/releases/download/v2.2.0/Colorocket-dual.xcframework.zip",
        checksum: "b7ad11191d64f6787f1c498de6bfdc96883cc4a748fd97fba8c76741f83df220"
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
