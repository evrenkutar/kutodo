// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "KuToDoCore",
    platforms: [.macOS(.v15), .iOS(.v18)],
    targets: [
        .target(name: "KuToDoCore", path: "KuToDo/Core"),
        .testTarget(name: "KuToDoTests", dependencies: ["KuToDoCore"], path: "Tests")
    ]
)
