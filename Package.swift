// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PanchaPlay",
    platforms: [.iOS(.v17)],
    dependencies: [.package(url: "https://github.com/Mohan-Pednekar-Studio/puzzlecore.git", revision: "4df73f0ecaf5706d1af7ab70c2f745464e1a7467")],
    targets: [
        .target(name: "PanchaPlay", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")],
                path: "ios/PanchaTarka", exclude: ["PanchaTarkaApp.swift", "PracticeHubView.swift", "DailyNativeViews.swift", "DailyBoardRenderers.swift", "HuntPracticeView.swift", "MeruPracticeView.swift", "LoopPracticeView.swift", "KnightPracticeView.swift", "RelayPracticeView.swift", "MillPracticeView.swift", "PanchaUI.swift", "PanchaPad.swift", "PanchaLaunchView.swift", "PanchaAds.swift", "PanchaFeel.swift", "PanchaHintTool.swift", "RemoveAds.swift", "Assets.xcassets"],
                sources: ["HintBank.swift", "PracticeHint.swift", "MeruPracticeState.swift", "PanchaNotes.swift", "NativePublicProfile.swift", "PracticeCatalog.swift", "PracticeGridMetrics.swift", "PanchaLaunchTiming.swift", "LocalDaily.swift", "LocalDailyPersistence.swift", "LocalDailyFileStore.swift", "LocalDailyCoordinator.swift", "LocalDailyBoardAdapter.swift", "LocalDailyPresentation.swift", "MagicSquareSession.swift", "PandiagonalSession.swift", "SquarePractice.swift", "HuntPracticeState.swift", "LoopPracticeState.swift", "KnightPracticeState.swift", "RelayPracticeState.swift", "MillPracticeState.swift"]),
        .testTarget(name: "PanchaPlayTests", dependencies: ["PanchaPlay"])
    ]
)
