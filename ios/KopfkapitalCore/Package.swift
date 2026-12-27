// swift-tools-version:5.9
// Kern der App: Lerninhalte, Aufgaben-Engine und Fortschritt – ohne Oberfläche,
// damit alles auch ohne Xcode (z. B. unter Linux) mit `swift test` geprüft werden kann.
import PackageDescription

let package = Package(
    name: "KopfkapitalCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "KopfkapitalCore", targets: ["KopfkapitalCore"]),
    ],
    targets: [
        .target(name: "KopfkapitalCore", resources: [.copy("Lang")]),
        .testTarget(
            name: "KopfkapitalCoreTests",
            dependencies: ["KopfkapitalCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
