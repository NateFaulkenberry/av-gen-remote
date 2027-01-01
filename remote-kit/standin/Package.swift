// swift-tools-version: 6.0
// A stand-in for AV Gen's side of the remote connection, a test client, and the code both share. Apple frameworks only.
import PackageDescription

let package = Package(
    name: "AVGenRemoteStandIn",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "RemoteContract", targets: ["RemoteContract"])],
    targets: [
        .target(name: "RemoteContract"),
        .executableTarget(name: "standin", dependencies: ["RemoteContract"], path: "Sources/StandIn"),
        .executableTarget(name: "testclient", dependencies: ["RemoteContract"], path: "Sources/TestClient"),
        .executableTarget(name: "make-vectors", dependencies: ["RemoteContract"], path: "Sources/MakeVectors"),
    ],
    swiftLanguageModes: [.v5]
)
