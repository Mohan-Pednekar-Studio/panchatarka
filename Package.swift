// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/mohanpednekar/puzzlecore.git", revision: "0b66a43863944228148525a862fcc0bc94c37831")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "Assets.xcassets"],
                sources: ["MagicSquareSession.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
