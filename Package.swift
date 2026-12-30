// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EdgePhone",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "EdgePhone",
            targets: ["EdgePhone"]
        )
    ],
    dependencies: [
        .package(url: "https://gitlab.linphone.org/BC/public/linphone-sdk-swift-ios.git", from: "5.5.53")
    ],
    targets: [
        .target(
            name: "EdgePhone",
            dependencies: [
                .product(name: "linphonesw", package: "linphone-sdk-swift-ios")
            ],
            path: "EdgePhone",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
