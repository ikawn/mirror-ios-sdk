// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "iKawnMirror",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "MirrorSDK", targets: ["MirrorSDK", "LiveKitWebRTC", "RustLiveKitUniFFI"]),
    ],
    targets: [
        .binaryTarget(name: "MirrorSDK", path: "Binary/MirrorSDK.xcframework"),
        .binaryTarget(
            name: "LiveKitWebRTC",
            url: "https://github.com/livekit/webrtc-xcframework/releases/download/144.7559.11/LiveKitWebRTC.xcframework.zip",
            checksum: "07c5caf718058af3c528dcabd257298c40e5a8527e4fb9f47c48336ba5899853"
        ),
        .binaryTarget(
            name: "RustLiveKitUniFFI",
            url: "https://github.com/livekit/livekit-uniffi-xcframework/releases/download/0.0.6/RustLiveKitUniFFI.xcframework.zip",
            checksum: "0d3f2ce159a224c728f8b131068d53bbf9b13d968cda0edc68a6a2290f2651ed"
        ),
    ]
)
