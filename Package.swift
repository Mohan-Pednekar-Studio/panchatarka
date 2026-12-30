// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/mohanpednekar/puzzlecore.git", revision: "1a47eba8e1639fc16e3732577dec20e33f8aa6b4")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "Assets.xcassets"],
                sources: ["MagicSquareSession.swift", "PandiagonalSession.swift", "SquarePractice.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
