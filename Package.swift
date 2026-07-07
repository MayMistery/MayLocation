// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MayLocation",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "MayLocation", targets: ["MayLocationApp"]),
        .library(name: "MayHook", type: .dynamic, targets: ["MayHook"]),
    ],
    targets: [
        .target(
            name: "MayCore",
            path: "Sources/MayCore"
        ),
        .executableTarget(
            name: "MayLocationApp",
            dependencies: ["MayCore"],
            path: "Sources/MayLocationApp"
        ),
        .target(
            name: "MayHook",
            dependencies: ["MayCore"],
            path: "Sources/MayHook",
            publicHeadersPath: "include",
            cSettings: [.unsafeFlags(["-fmodules"])],
            linkerSettings: [
                .linkedFramework("CoreLocation"),
                .linkedFramework("IOKit"),
                .linkedFramework("OpenGL"),
                .linkedFramework("Security"),
            ]
        ),
        .testTarget(
            name: "MayCoreTests",
            dependencies: ["MayCore"],
            path: "Tests/MayCoreTests",
            swiftSettings: [
                .unsafeFlags(["-F/Library/Developer/CommandLineTools/Library/Developer/Frameworks"])
            ],
            linkerSettings: [
                .unsafeFlags(["-F/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                              "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                              "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"])
            ]
        ),
    ]
)
