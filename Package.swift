// swift-tools-version: 5.9
import Foundation
import PackageDescription

let environment = ProcessInfo.processInfo.environment
let defaultNativeVersion = "2.0.0"
let defaultRegistry = "https://github.com/prtmax/colorful/releases/download"
let registryBase = (environment["COLORFUL_REGISTRY"] ?? defaultRegistry)
    .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

let variant = (environment["COLORFUL_VARIANT"] ?? "moxcms")
    .trimmingCharacters(in: .whitespacesAndNewlines)
    .lowercased()

let selectedBinaryName: String = {
    switch variant {
    case "", "moxcms":
        return "Colorful"
    case "lcms2":
        return "Colorful-lcms2"
    case "dual":
        return "Colorful-dual"
    default:
        fatalError("Unsupported COLORFUL_VARIANT '\(variant)'. Expected moxcms, lcms2, or dual.")
    }
}()

let localLibDir = environment["COLORFUL_LIB_DIR"]
let localXCFrameworkPath = environment["COLORFUL_XCFRAMEWORK_PATH"]
let useLocalLibDir = localLibDir != nil && !localLibDir!.isEmpty

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let atRepositoryRoot = FileManager.default.fileExists(atPath: root.appendingPathComponent("swift/Sources").path)
let sdkPath = atRepositoryRoot ? "swift/" : ""
let repoPath = atRepositoryRoot ? "" : "../"

let releaseTargets: [Target] = [
    // BEGIN COLORFUL NATIVE HASHES
    .binaryTarget(
        name: "Colorful",
        url: "https://github.com/prtmax/colorful/releases/download/v2.0.0/Colorful.xcframework.zip",
        checksum: "2a686b4914b464e7b5b52a411dbdb1c81d59fbc43f7dfe0e0ff1fad3945c28a1"
    ),
    .binaryTarget(
        name: "Colorful-lcms2",
        url: "https://github.com/prtmax/colorful/releases/download/v2.0.0/Colorful-lcms2.xcframework.zip",
        checksum: "8d073fac72c90dbdc8f621bfdf971c6e7dd1d7bf4823505d73f84a5581c30979"
    ),
    .binaryTarget(
        name: "Colorful-dual",
        url: "https://github.com/prtmax/colorful/releases/download/v2.0.0/Colorful-dual.xcframework.zip",
        checksum: "08e46d227b0a8b81bd47188fb8511604387a083c4ebb227b53bd69b8a23d262c"
    ),
    // END COLORFUL NATIVE HASHES
]

func binary(_ name: String, pins: [Target]) -> Target {
    let node = "ColorfulNative"
    if let xcPath = localXCFrameworkPath, !xcPath.isEmpty {
        return .binaryTarget(name: node, path: xcPath)
    }
    guard let pin = pins.first(where: { $0.name == name }),
          let source = pin.url.flatMap(URL.init(string:)),
          let checksum = pin.checksum else {
        // Pre-release fallback for local CI checkouts with a staged XCFramework.
        return .binaryTarget(name: node, path: repoPath + "dist/" + name + ".xcframework")
    }
    let tag = environment["COLORFUL_NATIVE_VERSION"].flatMap { raw -> String? in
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
            .linkedLibrary("colorful")
        ]
    } else {
        bridgeDeps = [.target(name: "ColorfulNative")]
    }

    return [
        .target(
            name: "CColorful",
            dependencies: bridgeDeps,
            path: sdkPath + "Sources/CColorful",
            cSettings: [
                .headerSearchPath("../../../c/include")
            ],
            linkerSettings: linkerSettings
        ),
        .target(
            name: "Colorful",
            dependencies: [.target(name: "CColorful")],
            path: sdkPath + "Sources/Colorful"
        ),
        .testTarget(
            name: "ColorfulTests",
            dependencies: [.target(name: "Colorful"), .target(name: "CColorful")],
            path: sdkPath + "Tests/ColorfulTests"
        )
    ]
}

let package = Package(
    name: "Colorful",
    platforms: [.macOS(.v10_15), .iOS(.v13)],
    products: [
        .library(name: "Colorful", targets: ["Colorful"])
    ],
    targets: (useLocalLibDir ? [] : [binary(selectedBinaryName, pins: releaseTargets)]) + makeTargets()
)
