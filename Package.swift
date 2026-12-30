// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/mohanpednekar/puzzlecore.git", revision: "68ed96973a435a0e673e6cc7e4f8635337ee3711")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "HuntPracticeView.swift", "Assets.xcassets"],
                sources: ["MagicSquareSession.swift", "PandiagonalSession.swift", "SquarePractice.swift", "HuntPracticeState.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
