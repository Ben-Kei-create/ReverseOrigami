// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Oriversi", targets: [
    .target(name: "Core", path: "Oriversi/Core"),
    .testTarget(name: "CoreTests", dependencies: ["Core"], path: "Tests")
])
