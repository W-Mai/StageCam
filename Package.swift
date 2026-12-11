// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StageCam",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "StageCam", targets: ["StageCam"])
    ],
    targets: [
        .executableTarget(
            name: "StageCam",
            path: "Sources/StageCam",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
