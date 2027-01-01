import SwiftUI

/// Puzzall's board controls in PanchaTarka's own colours. Presentation only.

/// One key per number: rounded panels with large rounded digits, a tick once
/// the number is on the board, and an outline while taking notes.
struct PanchaNumberPad: View {
    let symbols: [Int]
    let used: Set<Int>
    var chosen: Int? = nil
    var noteMode = false
    let disabled: Bool
    let onEnter: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let spacing: CGFloat = 6

    // Fullest row first; a narrower one is used when 44pt keys would not fit.
    private var rowSizes: [Int] {
        let count = symbols.count
        if count > 16 { return [9, 7, 6, 5] }
        if count > 9 { return [8, 4] }
        return count > 5 ? [count, (count + 1) / 2] : [max(1, count)]
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                grid([GridItem(.adaptive(minimum: 64), spacing: Self.spacing)])
            } else {
                ViewThatFits(in: .horizontal) {
                    row(0)
                    row(1)
                    row(2)
                    row(3)
                }
            }
        }
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1)
    }

    private func row(_ choice: Int) -> some View {
        let count = rowSizes[min(choice, rowSizes.count - 1)]
        let width = CGFloat(count) * 44 + CGFloat(count - 1) * Self.spacing
        let column = GridItem(.flexible(minimum: 44), spacing: Self.spacing)
        return grid(Array(repeating: column, count: count))
            .frame(minWidth: width, idealWidth: width, maxWidth: .infinity)
    }

    private func grid(_ columns: [GridItem]) -> some View {
        LazyVGrid(columns: columns, spacing: Self.spacing) {
            ForEach(symbols, id: \.self) { value in
                PanchaNumberKey(value: value, used: used.contains(value), chosen: chosen == value,
                                noteMode: noteMode, compact: symbols.count > 9) {
                    if noteMode { PanchaFeel.play(.mark) } // A number is felt where it lands.
                    onEnter(value)
                }
            }
        }
    }
}

private struct PanchaNumberKey: View {
    let value: Int
    let used: Bool
    let chosen: Bool
    let noteMode: Bool
    let compact: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: action) {
            VStack(spacing: 1) {
                Text(String(value))
                    .font(.system(compact ? .title3 : .title2, design: .rounded)
                        .weight(noteMode ? .regular : .semibold))
                    .fixedSize()
                Text(used ? "✓" : " ").font(.caption2).foregroundStyle(palette.muted)
            }
            .foregroundStyle(chosen ? palette.surface : palette.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(chosen ? palette.accent : palette.tint, in: shape)
            .overlay(shape.strokeBorder(noteMode ? palette.gold : palette.line,
                                        lineWidth: noteMode ? 2 : 1))
            .contentShape(shape)
            .opacity(used && !noteMode && !chosen ? 0.45 : 1)
        }
        .buttonStyle(PanchaPressStyle())
        .accessibilityLabel((noteMode ? "Note " : "Enter ") + String(value))
        .accessibilityValue(used ? "Already on the board" : "")
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
    }
}

/// A cell's number, or its pencil marks while it is empty.
struct PanchaCellText: View {
    let value: Int?
    var notes: [Int] = []
    var bold = false

    var body: some View {
        if let value {
            Text(String(value))
                .font(.system(.title2, design: .rounded).weight(bold ? .bold : .medium).monospacedDigit())
        } else if notes.isEmpty {
            Text(" ").font(.title2)
        } else {
            Text(notes.map(String.init).joined(separator: " "))
                .font(.caption2.monospacedDigit())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
        }
    }
}

/// The goal and progress in one card above a board.
struct PanchaStatusCard: View {
    let title: String
    var detail: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                Text(title).font(.headline)
                Spacer(minLength: 8)
                if let detail { Text(detail).font(.subheadline.monospacedDigit()) }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                if let detail { Text(detail).font(.subheadline.monospacedDigit()) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.tint, in: shape)
        .overlay(shape.strokeBorder(palette.line))
    }
}

/// Menus that reach every board point without a precise tap. Always shown to
/// VoiceOver and Switch Control; everyone else opens them with the list button.
struct PanchaMoveList<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var shown = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    var body: some View {
        let assistive = voiceOver || switchControl
        VStack(spacing: 6) {
            if !assistive {
                PanchaHeaderTool(symbol: "list.bullet", label: "Move list", isOn: shown) { shown.toggle() }
            }
            if shown || assistive {
                VStack(spacing: 6) { content }.buttonStyle(.bordered)
            }
        }
    }
}
