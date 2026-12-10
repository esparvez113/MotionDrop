// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MotionDrop",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "MotionDrop",
            path: "MotionDrop",
            exclude: [
                "Assets.xcassets",
                "Info.plist",
                "MotionDrop.entitlements",
                "Resources"
            ]
        )
    ]
)
