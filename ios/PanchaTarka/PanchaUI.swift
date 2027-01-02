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

/// The heritage visual grammar. Content cards share a silhouette, line and
/// ink; smaller controls keep a distinct, compact radius. Native glass chrome,
/// the banyan, and each board's own artwork are not replaced by cards.
enum PanchaDesign {
    static let sectionSpacing: CGFloat = 12
    static let cardInset: CGFloat = 12
    static let cardRadius: CGFloat = 20
    static let controlRadius: CGFloat = 14
    static let iconRadius: CGFloat = 12
    static let pageInset: CGFloat = 18
    static let pageVertical: CGFloat = 14
    static let headingFont = Font.system(.title2, design: .serif).weight(.semibold)
    static let sectionHeadingFont = Font.system(.headline, design: .serif).weight(.semibold)
}

private struct PanchaCardSurface: ViewModifier {
    let compact: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let palette = PanchaPalette(scheme)
        let shape = RoundedRectangle(cornerRadius: compact ? PanchaDesign.controlRadius : PanchaDesign.cardRadius,
                                     style: .continuous)
        content
            .background(palette.tint, in: shape)
            .overlay { shape.strokeBorder(palette.line).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

private struct PanchaNavigationTheme: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.tint(PanchaPalette(scheme).accent)
    }
}

/// Maintain the system Form/List interaction model (including swipe actions)
/// while giving those surfaces the same paper, forest and gold as the game.
private struct PanchaListTheme: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let palette = PanchaPalette(scheme)
        content
            .scrollContentBackground(.hidden)
            .background(palette.surface.ignoresSafeArea())
            .foregroundStyle(palette.ink)
            .tint(palette.accent)
    }
}

private struct PanchaListRow: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.listRowBackground(PanchaPalette(scheme).tint)
    }
}

extension View {
    func panchaCardSurface(compact: Bool = false) -> some View {
        modifier(PanchaCardSurface(compact: compact))
    }
    func panchaNavigationTheme() -> some View { modifier(PanchaNavigationTheme()) }
    func panchaListTheme() -> some View { modifier(PanchaListTheme()) }
    func panchaListRow() -> some View { modifier(PanchaListRow()) }
}

struct PanchaCardIcon: View {
    let symbol: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let palette = PanchaPalette(scheme)
        Image(systemName: symbol)
            .font(.title3.weight(.semibold))
            .foregroundStyle(palette.accent)
            .frame(minWidth: 44, minHeight: 44)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: PanchaDesign.iconRadius))
            .accessibilityHidden(true)
    }
}

/// Catalogue, compact Today list and Friends use one row geometry. At
/// accessibility sizes the title can take the full width, with no truncation.
struct PanchaCardRowLayout<Names: View, Accessory: View>: View {
    let symbol: String
    private let names: () -> Names
    private let accessory: () -> Accessory
    @Environment(\.dynamicTypeSize) private var typeSize

    init(symbol: String, @ViewBuilder names: @escaping () -> Names,
         @ViewBuilder accessory: @escaping () -> Accessory) {
        self.symbol = symbol
        self.names = names
        self.accessory = accessory
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack { PanchaCardIcon(symbol: symbol); Spacer(minLength: 8); accessory() }
                    names()
                }
            } else {
                HStack(spacing: 10) {
                    PanchaCardIcon(symbol: symbol)
                    names()
                    accessory()
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, PanchaDesign.cardInset)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .panchaCardSurface()
        .contentShape(Rectangle())
    }
}

/// One compact, dual-script header and one settings destination on every hub.
/// Only the actual landing receives the splash's measured destinations.
struct PanchaHubHeader: View {
    var title: String? = nil
    var subtitle: String? = nil
    var landing = false
    @Environment(\.panchaLaunchLanding) private var inheritedLanding
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                PanchaBrandTitle(compact: true)
                    .environment(\.panchaLaunchLanding, landing || inheritedLanding)
                    .frame(maxWidth: .infinity)
                PanchaSettingsGear()
            }
            if let title, let subtitle {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(PanchaDesign.headingFont)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle).font(.subheadline).foregroundStyle(palette.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Every rules route uses the same readable surface and typography; the exact
/// family-specific copy and native dismissal stay with the calling screen.
struct PanchaRulesSheet: View {
    let family: PracticeFamily
    var title: String? = nil
    let paragraphs: [String]
    let done: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        NavigationStack {
            PracticePage {
                VStack(alignment: .leading, spacing: PanchaDesign.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title ?? family.name).font(PanchaDesign.headingFont)
                            .accessibilityAddTraits(.isHeader)
                        Text(family.regionalName).font(.headline).foregroundStyle(palette.gold)
                    }
                    ForEach(paragraphs, id: \.self) { paragraph in
                        Text(paragraph).font(.body)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("How to play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", action: done) } }
        }
        .panchaNavigationTheme()
        .presentationDetents([.medium, .large])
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
        Group {
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                // Use a single row only if all three names and the real
                // tools fit; do not squeeze titles next to three buttons.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 8) {
                        names.fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 0)
                        toolRow
                    }
                    stacked
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            names
                .fixedSize(horizontal: false, vertical: true)
            toolRow
        }
    }

    private var names: some View {
        let palette = PanchaPalette(scheme)
        return VStack(alignment: .leading, spacing: 3) {
            Text(title ?? family.name)
                .font(PanchaDesign.headingFont)
                .accessibilityAddTraits(.isHeader)
            Text(family.regionalName).font(.headline).foregroundStyle(palette.gold)
            Text(subtitle ?? family.description).font(.subheadline).foregroundStyle(palette.muted)
            if let level { PanchaDifficultyBadge(level: level) }
        }
        .multilineTextAlignment(.leading)
    }

    private var toolRow: some View {
        HStack(spacing: 0) { tools }
            .fixedSize(horizontal: true, vertical: false)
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

    init(symbol: String, label: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.isOn = isOn
        self.action = {
            PanchaFeel.play(.toggle)
            action()
        }
    }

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

/// Solo help belongs in the native trailing toolbar, not under the board.
struct PanchaToolbarCheck: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button {
            PanchaFeel.play(.toggle)
            action()
        } label: {
            Image(systemName: isOn ? "checkmark.circle.fill" : "checkmark.circle")
        }
        .accessibilityLabel("Check")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Restart sits next to How to play. It asks first, because it takes out
/// every move on the board.
struct PanchaRestartTool: View {
    private let restart: () -> Void
    @State private var asking = false

    init(restart: @escaping () -> Void) { self.restart = restart }

    var body: some View {
        PanchaHeaderTool(symbol: "arrow.counterclockwise", label: "Restart") { asking = true }
            .confirmationDialog("Restart this puzzle?", isPresented: $asking, titleVisibility: .visible) {
                Button("Restart", role: .destructive) {
                    PanchaFeel.play(.destructive)
                    restart()
                }
                Button("Keep playing", role: .cancel) {}
            } message: { Text("Your moves will be taken out. The puzzle stays the same.") }
    }
}

extension View {
    /// How to play opens by itself the first time a player meets a puzzle type.
    func panchaFirstRules(_ family: PracticeFamily, isPresented: Binding<Bool>) -> some View {
        onAppear {
            let key = "panchatarka.rules.seen.\(family.rawValue).v1"
            guard !UserDefaults.standard.bool(forKey: key) else { return }
            UserDefaults.standard.set(true, forKey: key)
            isPresented.wrappedValue = true
        }
    }
}

/// A play tool under the board: icon over caption, sharing the row equally.
struct PanchaTool: View {
    let title: String
    let symbol: String
    var isOn = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    init(title: String, symbol: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.isOn = isOn
        self.action = {
            PanchaFeel.playTool(symbol)
            action()
        }
    }

    var body: some View {
        let palette = PanchaPalette(scheme)
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3).accessibilityHidden(true)
                Text(title).font(.caption.weight(.medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(palette.ink)
            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 8)
            .background(isOn ? palette.gold.opacity(0.32) : palette.tint,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isOn ? palette.gold : palette.line, lineWidth: isOn ? 2 : 1))
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(PanchaPressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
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
    private let compactOnly: Bool
    private let choose: (Difficulty) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    init<Levels: Sequence>(levels: Levels, selected: Difficulty, disabled: Bool,
                           compactOnly: Bool = false,
                           choose: @escaping (Difficulty) -> Void) where Levels.Element == Difficulty {
        self.levels = Array(levels)
        self.selected = selected
        self.disabled = disabled
        self.compactOnly = compactOnly
        self.choose = choose
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                menu
            } else if compactOnly {
                menu
            } else {
                ViewThatFits(in: .horizontal) {
                    chips(meter: true)
                    chips(meter: false)
                    menu
                }
            }
        }
        .opacity(disabled ? 0.6 : 1)
    }

    private func chips(meter: Bool) -> some View {
        let palette = PanchaPalette(scheme)
        return HStack(spacing: 4) {
            ForEach(levels) { level in
                let active = level == selected
                Button { choose(level) } label: {
                    VStack(spacing: 3) {
                        if meter {
                            PanchaDifficultyBadge(level: level, showsLabel: false)
                                .accessibilityHidden(true)
                        }
                        Text(PanchaDifficultyBadge.title(level))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                    .background(active ? palette.accent : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(active ? palette.surface : palette.ink)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PanchaPressStyle())
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .disabled(disabled)
            }
        }
        .padding(4)
        .background(palette.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var menu: some View {
        Menu {
            ForEach(levels) { level in
                Button { choose(level) } label: {
                    if level == selected {
                        Label(PanchaDifficultyBadge.title(level), systemImage: "checkmark")
                    } else {
                        Text(PanchaDifficultyBadge.title(level))
                    }
                }
                .accessibilityLabel(PanchaDifficultyBadge.title(level) + (level == selected ? ", selected" : ""))
            }
        } label: {
            HStack(spacing: 8) {
                if typeSize.isAccessibilitySize {
                    Text("Difficulty: " + PanchaDifficultyBadge.title(selected))
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                } else if compactOnly {
                    PanchaDifficultyBadge(level: selected)
                } else {
                    Text("Difficulty").font(.subheadline.weight(.semibold))
                    PanchaDifficultyBadge(level: selected)
                }
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Difficulty: " + PanchaDifficultyBadge.title(selected))
        .accessibilityHint("Choose a difficulty")
        .disabled(disabled)
    }
}

struct PanchaSolvedCard: View {
    private static let anchor = "pancha-solved"
    var title = "Solved!"
    var detail: String? = nil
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
            Text(title).font(PanchaDesign.headingFont)
            if let detail {
                Text(detail).font(.subheadline).multilineTextAlignment(.center)
            }
            if let next {
                Button(action: next) {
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
        .padding(PanchaDesign.cardInset)
        .panchaCardSurface()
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
    /// Felt only when a board on screen turns solved, not when a solved
    /// board is reopened (the previous value is then nil).
    func panchaSolvedFeedback(_ solved: Bool?) -> some View {
        onChange(of: solved) { old, new in
            if old == false && new == true { PanchaFeel.play(.solved) }
        }
    }
}

private struct PanchaWindowKey: EnvironmentKey {
    static let defaultValue = PanchaWindowLayout.phone
}

extension EnvironmentValues {
    /// Set by a `PracticePage` that adapts to wide windows.
    var panchaWindow: PanchaWindowLayout {
        get { self[PanchaWindowKey.self] }
        set { self[PanchaWindowKey.self] = newValue }
    }
}

/// Two parts of a page, side by side when the window allows and stacked when it
/// does not. Only the layout changes on rotation, so both keep their state.
struct PanchaSplit<First: View, Second: View>: View {
    private let landscapeOnly: Bool
    private let spacing: CGFloat
    private let first: () -> First
    private let second: () -> Second
    @Environment(\.panchaWindow) private var window

    /// A board and its controls split only in landscape; cards split whenever wide.
    init(landscapeOnly: Bool = true, spacing: CGFloat = 12,
         @ViewBuilder first: @escaping () -> First, @ViewBuilder second: @escaping () -> Second) {
        self.landscapeOnly = landscapeOnly
        self.spacing = spacing
        self.first = first
        self.second = second
    }

    var body: some View {
        let split = landscapeOnly ? window.beside : window.wide
        let layout = split ? AnyLayout(HStackLayout(alignment: .top, spacing: 24))
            : AnyLayout(VStackLayout(spacing: spacing))
        layout {
            VStack(spacing: spacing) { first() }
                .frame(maxWidth: split && landscapeOnly ? CGFloat(window.boardLimit) : .infinity)
                .frame(maxWidth: .infinity)
            VStack(spacing: spacing) { second() }.frame(maxWidth: .infinity)
        }
    }
}

/// Cards in one column, or two on a wide window.
struct PanchaColumns<Content: View>: View {
    private let content: () -> Content
    @Environment(\.panchaWindow) private var window

    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
                                 count: window.columns), spacing: 10) {
            content()
        }
    }
}
