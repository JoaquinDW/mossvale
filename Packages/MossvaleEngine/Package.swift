// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MossvaleEngine",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MossvaleEngine", targets: ["MossvaleEngine"])],
    targets: [
        .target(name: "MossvaleEngine", resources: [.copy("Content")]),
        .testTarget(name: "MossvaleEngineTests", dependencies: ["MossvaleEngine"], resources: [.copy("Fixtures")]),
    ]
)
