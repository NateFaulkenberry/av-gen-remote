// swift-tools-version: 6.2
// The kit's own test client, unchanged, over our connection instead of the kit's `Link`. Run scripts/check-connection.sh.
import PackageDescription

let package = Package(
    name: "KitChecks",
    platforms: [.macOS(.v26)],
    dependencies: [.package(path: "../../RemoteCore"), .package(path: "../../remote-kit/standin")],
    targets: [
        .executableTarget(name: "testclient", dependencies: ["RemoteCore", .product(name: "RemoteContract", package: "standin")], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
