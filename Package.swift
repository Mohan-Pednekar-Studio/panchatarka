// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/Mohan-Pednekar-Studio/puzzlecore.git", revision: "851572625a7ec2fa475ffa309099ea54223e147f")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "PracticeHubView.swift", "DailyNativeViews.swift", "DailyBoardRenderers.swift", "HuntPracticeView.swift", "MeruPracticeView.swift", "LoopPracticeView.swift", "KnightPracticeView.swift", "RelayPracticeView.swift", "MillPracticeView.swift", "PanchaUI.swift", "PanchaLaunchView.swift", "PanchaAds.swift", "PanchaHintTool.swift", "RemoveAds.swift", "Assets.xcassets"],
                sources: ["PracticeHint.swift", "NativePublicProfile.swift", "PracticeCatalog.swift", "PracticeGridMetrics.swift", "PanchaLaunchTiming.swift", "LocalDaily.swift", "LocalDailyPersistence.swift", "LocalDailyFileStore.swift", "LocalDailyCoordinator.swift", "LocalDailyBoardAdapter.swift", "LocalDailyPresentation.swift", "MagicSquareSession.swift", "PandiagonalSession.swift", "SquarePractice.swift", "HuntPracticeState.swift", "LoopPracticeState.swift", "KnightPracticeState.swift", "RelayPracticeState.swift", "MillPracticeState.swift", "MeruPracticeState.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
