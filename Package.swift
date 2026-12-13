// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Oriversi", platforms: [.macOS(.v12), .iOS(.v17)], targets: [
    .target(name: "Core", path: "Oriversi/Core"),
    .testTarget(name: "CoreTests", dependencies: ["Core"], path: "Tests")
])
