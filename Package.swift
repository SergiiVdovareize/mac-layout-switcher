// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LayoutSwitcher",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "LayoutSwitcherCore",
            targets: ["LayoutSwitcherCore"]
        ),
        .executable(
            name: "LayoutSwitcher",
            targets: ["LayoutSwitcherApp"]
        )
    ],
    targets: [
        .target(
            name: "LayoutSwitcherCore",
            path: "Sources/LayoutSwitcherCore"
        ),
        .executableTarget(
            name: "LayoutSwitcherApp",
            dependencies: ["LayoutSwitcherCore"],
            path: "Sources/LayoutSwitcherApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "LayoutSwitcherCoreTests",
            dependencies: ["LayoutSwitcherCore"],
            path: "Tests/LayoutSwitcherCoreTests"
        )
    ]
)
