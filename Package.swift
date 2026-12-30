// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/mohanpednekar/puzzlecore.git", revision: "ae9770d73715c3b558c247baf21b02715ad78a53")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "HuntPracticeView.swift", "LoopPracticeView.swift", "KnightPracticeView.swift", "Assets.xcassets"],
                sources: ["MagicSquareSession.swift", "PandiagonalSession.swift", "SquarePractice.swift", "HuntPracticeState.swift", "LoopPracticeState.swift", "KnightPracticeState.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
