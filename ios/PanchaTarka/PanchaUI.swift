import SwiftUI
import PuzzleMechanics

/// Shared controls, laid out like the sister game Puzzall in PanchaTarka's own
/// colours: help beside the puzzle title, plain play tools under the board,
/// rounded cards and a difficulty meter. Presentation only.
struct PanchaPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// Title leading; help (Check, How to play, New puzzle) trailing.
struct PanchaPuzzleHeader<Tools: View>: View {
    private let family: PracticeFamily
    private let title: String?
    private let subtitle: String?
    private let level: Difficulty?
    private let tools: Tools
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    init(family: PracticeFamily, title: String? = nil, subtitle: String? = nil,
         level: Difficulty? = nil, @ViewBuilder tools: () -> Tools) {
        self.family = family
        self.title = title
        self.subtitle = subtitle
        self.level = level
        self.tools = tools()
    }

    var body: some View {
        let palette = PanchaPalette(scheme)
        // Large text gets the full width, with the tools on their own row.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(title ?? family.name)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(family.regionalName).font(.headline).foregroundStyle(palette.gold)
                Text(subtitle ?? family.description).font(.subheadline).foregroundStyle(palette.muted)
                if let level { PanchaDifficultyBadge(level: level) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) { tools }
        }
    }
}

/// A round button beside the title, drawn small with a full-size tap target.
struct PanchaHeaderTool: View {
    let symbol: String
    let label: String
    var isOn = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let palette = PanchaPalette(scheme)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? palette.surface : palette.ink)
                .frame(width: 34, height: 34)
                .background(isOn ? palette.accent : palette.tint, in: Circle())
                .overlay(Circle().strokeBorder(palette.line))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PanchaPressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A play tool under the board: icon over caption, sharing the row equally.
struct PanchaTool: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let palette = PanchaPalette(scheme)
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3)
                Text(title).font(.caption2.weight(.medium))
            }
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 8)
            .background(palette.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.line))
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PanchaPressStyle())
    }
}

/// Rising bars out of five beside the tier's name, so it reads without colour.
struct PanchaDifficultyBadge: View {
    let level: Difficulty
    var showsLabel = true
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 10

    var body: some View {
        HStack(spacing: 5) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(1...5, id: \.self) { bar in
                    RoundedRectangle(cornerRadius: 1)
                        .frame(width: height * 0.3, height: height * (0.2 + 0.2 * CGFloat(bar)))
                        .opacity(bar <= Self.rank(level) ? 1 : 0.25)
                }
            }
            if showsLabel { Text(Self.title(level)).font(.caption.weight(.semibold)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.title(level) + " difficulty")
    }

    static func title(_ level: Difficulty) -> String {
        switch level {
        case .beginner: "Beginner"
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        case .expert: "Expert"
        }
    }

    private static func rank(_ level: Difficulty) -> Int {
        switch level {
        case .beginner: 1
        case .easy: 2
        case .medium: 3
        case .hard: 4
        case .expert: 5
        }
    }
}

struct PanchaDifficultyBar: View {
    private let levels: [Difficulty]
    private let selected: Difficulty
    private let disabled: Bool
    private let choose: (Difficulty) -> Void
    @Environment(\.colorScheme) private var scheme

    init<Levels: Sequence>(levels: Levels, selected: Difficulty, disabled: Bool,
                           choose: @escaping (Difficulty) -> Void) where Levels.Element == Difficulty {
        self.levels = Array(levels)
        self.selected = selected
        self.disabled = disabled
        self.choose = choose
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            chips(meter: true)
            chips(meter: false)
            menu
        }
        .opacity(disabled ? 0.6 : 1)
    }

    private func chips(meter: Bool) -> some View {
        let palette = PanchaPalette(scheme)
        return HStack(spacing: 4) {
            ForEach(levels) { level in
                let active = level == selected
                Button { choose(level) } label: {
                    HStack(spacing: 6) {
                        if meter {
                            PanchaDifficultyBadge(level: level, showsLabel: false)
                                .accessibilityHidden(true)
                        }
                        Text(PanchaDifficultyBadge.title(level))
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(active ? palette.accent : Color.clear, in: Capsule())
                    .foregroundStyle(active ? palette.surface : palette.ink)
                    .contentShape(Capsule())
                }
                .buttonStyle(PanchaPressStyle())
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .disabled(disabled)
            }
        }
        .padding(4)
        .background(palette.tint, in: Capsule())
    }

    private var menu: some View {
        Menu {
            ForEach(levels) { level in
                Button(PanchaDifficultyBadge.title(level)) { choose(level) }
            }
        } label: {
            PanchaDifficultyBadge(level: selected).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(disabled)
    }
}

struct PanchaSolvedCard: View {
    private static let anchor = "pancha-solved"
    var title = "Solved!"
    var nextTitle = "Play another"
    var next: (() -> Void)? = nil
    @State private var shown = false
    @Environment(\.panchaScroll) private var scroll
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = PanchaPalette(scheme)
        VStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(palette.gold)
                .scaleEffect(shown || reduceMotion ? 1 : 0.4)
                .accessibilityHidden(true)
            Text(title).font(.system(.title2, design: .serif).weight(.semibold))
            if let next {
                Button { PanchaAds.shared.continueAfterSolve(then: next) } label: {
                    Text(nextTitle).font(.headline)
                        .foregroundStyle(palette.surface)
                        .padding(.horizontal, 28)
                        .frame(minHeight: 44)
                        .background(palette.accent, in: Capsule())
                }
                .buttonStyle(PanchaPressStyle())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(palette.tint, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.line))
        .id(Self.anchor)
        .task {
            // The card sits under the board, which can be below the fold.
            await Task.yield()
            withAnimation(reduceMotion ? nil : .easeInOut) { scroll?.scrollTo(Self.anchor) }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.55)) {
                shown = true
            }
        }
    }
}

private struct PanchaScrollKey: EnvironmentKey {
    static let defaultValue: ScrollViewProxy? = nil
}

extension EnvironmentValues {
    /// The enclosing `PracticePage` scroller.
    var panchaScroll: ScrollViewProxy? {
        get { self[PanchaScrollKey.self] }
        set { self[PanchaScrollKey.self] = newValue }
    }
}

extension View {
    /// Buzz only when a board on screen turns solved, not when a solved
    /// board is reopened (the previous value is then nil).
    func panchaSolvedFeedback(_ solved: Bool?) -> some View {
        sensoryFeedback(trigger: solved) { old, new in
            old == false && new == true ? .success : nil
        }
        // The same transition paces ads, so revisits and repeat taps never count.
        .onChange(of: solved) { old, new in
            if old == false && new == true { PanchaAds.shared.puzzleSolved() }
        }
    }
}
