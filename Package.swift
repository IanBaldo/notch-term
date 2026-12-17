// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchTerminal",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "NotchTerminal",
            targets: ["NotchTerminal"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.0.0")
    ],
    targets: [
        .executableTarget(
            name: "NotchTerminal",
            dependencies: [
                .product(name: "SwiftTerm", package: "SwiftTerm")
            ],
            path: "NotchTerminal",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon")
            ]
        ),
        .testTarget(
            name: "NotchTerminalTests",
            dependencies: ["NotchTerminal"],
            path: "Tests/NotchTerminalTests"
        )
    ]
)
