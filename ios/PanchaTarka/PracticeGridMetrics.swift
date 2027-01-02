/// Pure layout contract for the current numeric board, independent of
/// device, orientation, rendering state and puzzle mechanics.
struct PracticeGridMetrics: Equatable {
    static let minimumTouch = 44.0
    let columns: Int
    let minimumCell: Double
    let spacing: Double
    let inset: Double

    var minimumWidth: Double {
        Double(columns) * minimumCell + Double(max(0, columns - 1)) * spacing + 2 * inset
    }

    static func regular(columns: Int, scaledCell: Double) -> Self {
        Self(columns: columns, minimumCell: max(minimumTouch, scaledCell), spacing: 3, inset: 6)
    }

    static func compact(columns: Int, scaledCell: Double) -> Self {
        Self(columns: columns, minimumCell: max(minimumTouch, scaledCell), spacing: 2, inset: 4)
    }
}

/// How a window is laid out, following the shared puzzle game rules: from 700
/// points wide, lists use two columns; a board sits beside its controls only
/// when the window is also wider than it is tall. Large accessibility text
/// stays in one column.
struct PanchaWindowLayout: Equatable, Sendable {
    static let wideWidth = 700.0
    static let phone = Self(width: 0, height: 0, accessibilityText: false)
    let wide: Bool
    let beside: Bool
    /// Side by side, the widest a board gets, so that a square one still fits
    /// a short window with its header above it.
    let boardLimit: Double

    init(width: Double, height: Double, accessibilityText: Bool) {
        wide = !accessibilityText && width >= Self.wideWidth
        beside = wide && width > height
        boardLimit = max(320, height - 400)
    }

    /// The widest a page's content gets.
    var pageWidth: Double { beside ? 1_000 : wide ? 680 : 520 }
    var columns: Int { wide ? 2 : 1 }
}
