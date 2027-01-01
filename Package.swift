// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SoccerDataKit",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [.library(name: "SoccerDataKit", targets: ["SoccerDataKit"])],
    targets: [
        .target(name: "SoccerDataKit"),
        .testTarget(name: "SoccerDataKitTests", dependencies: ["SoccerDataKit"]),
    ],
    swiftLanguageModes: [.v5]
)
