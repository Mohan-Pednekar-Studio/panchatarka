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
