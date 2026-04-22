// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VCFQRGenerator",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/CoreOffice/CoreXLSX.git", from: "0.14.0"),
    ],
    targets: [
        .executableTarget(
            name: "VCFQRGenerator",
            dependencies: [
                .product(name: "CoreXLSX", package: "CoreXLSX"),
            ],
            path: "Sources/VCFQRGenerator",
            resources: [
                .process("Assets.xcassets"),
                .copy("Resources/pixelancer_logo.png"),
                .copy("Resources/app_icon.png"),
                .copy("Resources/Business Cards Template.xlsx"),
            ]
        ),
    ]
)
