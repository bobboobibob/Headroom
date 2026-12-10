// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HeadroomCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "HeadroomCore", targets: ["HeadroomCore"])],
    dependencies: [.package(url: "https://github.com/jpsim/Yams", exact: "6.2.2")],
    targets: [
        .target(name: "HeadroomCore", dependencies: [.product(name: "Yams", package: "Yams")]),
        .testTarget(name: "HeadroomCoreTests", dependencies: ["HeadroomCore"])
    ],
    swiftLanguageModes: [.v6]
)
