// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "RemoteCore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "RemoteCore", targets: ["RemoteCore"])],
    dependencies: [.package(path: "../remote-kit/standin")],
    targets: [
        .target(name: "RemoteCore", dependencies: [.product(name: "RemoteContract", package: "standin")], swiftSettings: [.treatAllWarnings(as: .error)]),
        // The kit's vectors and schema are read from remote-kit/ by the tests. They are never a resource of a target.
        .testTarget(name: "RemoteCoreTests", dependencies: ["RemoteCore", .product(name: "RemoteContract", package: "standin")], swiftSettings: [.treatAllWarnings(as: .error)]),
    ]
)
