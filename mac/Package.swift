// swift-tools-version:5.9
import PackageDescription

var destinos: [Target] = [
    .target(name: "Nucleo"),
    .executableTarget(name: "Pruebas", dependencies: ["Nucleo"]),
]
#if os(macOS)
destinos.append(.executableTarget(name: "UsoIA", dependencies: ["Nucleo"]))
#endif

let package = Package(name: "UsoIA", platforms: [.macOS(.v13)], targets: destinos)
