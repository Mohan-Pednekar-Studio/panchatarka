import SwiftUI

/// Separate daily and practice routes share navigation and visual language,
/// never storage. Daily coordinator remains local-only.
@MainActor struct PracticeHubView: View {
    private enum Tab: Hashable { case explore, today, collection }
    @State private var tab: Tab = .today
    @StateObject private var dailyModel = DailyHubModel()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationStack {
            TabView(selection: $tab) {
                ExplorePracticeView()
                    .panchaAdBanner()
                    .tabItem { Label("Explore", systemImage: "map") }.tag(Tab.explore)
                DailyTodayView(model: dailyModel, showCollection: { tab = .collection })
                    .panchaAdBanner()
                    .tabItem { Label("Today", systemImage: "leaf") }.tag(Tab.today)
                CollectionPracticeView()
                    .panchaAdBanner()
                    .tabItem { Label("Collection", systemImage: "books.vertical") }.tag(Tab.collection)
            }
            .tint(PanchaPalette(scheme).accent)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LocalDailySlot.self) { slot in
                DailyBoardScreen(slot: slot, model: dailyModel)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
                    .toolbar(.hidden, for: .tabBar)
            }
            .navigationDestination(for: PracticeFamily.self) { family in
                PracticeDestination(family: family)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
                    .toolbar(.hidden, for: .tabBar)
            }
        }
    }
}

/// The public product presents real local practice directly. It uses the
/// same titled collection, family routes, existing boards and durable saves
/// as Internal Dev without creating a daily model or route.
@MainActor struct PublicPracticeHubView: View {
    private let admitted = NativePublicProfile.isAdmitted(bundle: .main)

    var body: some View {
        NavigationStack {
            if admitted {
                CollectionPracticeView()
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: PracticeFamily.self) { family in
                        PracticeDestination(family: family)
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar(.visible, for: .navigationBar)
                    }
            } else {
                PracticePage {
                    VStack(spacing: 14) {
                        PanchaBrandTitle()
                        Text("Unable to open this version.")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text("Please update the app.")
                            .font(.subheadline)
                    }
                    .multilineTextAlignment(.center)
                }
            }
        }
    }
}

private struct PracticeDestination: View {
    let family: PracticeFamily
    var body: some View {
        // One typed route per already-available family. Existing practice
        // views own their state, replay, difficulty, confirmation and saving.
        switch family {
        case .magic: SquarePracticeView(family: .magic)
        case .pandiagonal: SquarePracticeView(family: .pandiagonal)
        case .hunt: PracticePage { HuntPracticeView() }
        case .loop: PracticePage { LoopPracticeView() }
        case .knight: PracticePage { KnightPracticeView() }
        case .relay: PracticePage { RelayPracticeView() }
        case .mill: PracticePage { MillPracticeView() }
        }
    }
}

struct PanchaPalette {
    let scheme: ColorScheme
    init(_ scheme: ColorScheme) { self.scheme = scheme }
    var dark: Bool { scheme == .dark }
    var surface: Color { dark ? Color(red: 0.06, green: 0.12, blue: 0.10) : Color(red: 0.98, green: 0.95, blue: 0.89) }
    var ink: Color { dark ? Color(red: 0.98, green: 0.94, blue: 0.84) : Color(red: 0.10, green: 0.26, blue: 0.21) }
    var muted: Color { ink.opacity(0.80) }
    var accent: Color { dark ? Color(red: 0.94, green: 0.75, blue: 0.40) : Color(red: 0.15, green: 0.37, blue: 0.29) }
    var gold: Color { dark ? Color(red: 0.95, green: 0.75, blue: 0.40) : Color(red: 0.52, green: 0.31, blue: 0.09) }
    var tint: Color { dark ? Color(red: 0.12, green: 0.23, blue: 0.19) : Color(red: 0.89, green: 0.92, blue: 0.83) }
    var line: Color { ink.opacity(0.22) }
    var alert: Color { dark ? .orange : Color(red: 0.68, green: 0.33, blue: 0.21) }
}

/// A consistent board/screen container, not a panel around the whole game.
struct PracticePage<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    var body: some View {
        let palette = PanchaPalette(scheme)
        ScrollViewReader { proxy in
            ScrollView {
                content()
                    .environment(\.panchaScroll, proxy)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(palette.surface.ignoresSafeArea())
        .foregroundStyle(palette.ink)
        .tint(palette.accent)
    }
}

private struct HubHeading: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PanchaBrandTitle().frame(maxWidth: .infinity)
            Divider()
            Text(title).font(.system(.largeTitle, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TodayPracticeView: View {
    let showCollection: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        PracticePage {
            VStack(alignment: .leading, spacing: 18) {
                HubHeading(title: "Practice today", subtitle: "Five places to start. Choose any puzzle.")
                if typeSize.isAccessibilitySize {
                    practiceList
                } else {
                    ViewThatFits(in: .horizontal) {
                        banyan.frame(minWidth: 340)
                        practiceList
                    }
                }
                Button(action: showCollection) {
                    HStack {
                        Label("All puzzles", systemImage: "books.vertical")
                            .font(.headline)
                        Spacer(minLength: 6)
                        Text("\(PracticeFamily.allCases.count)").font(.subheadline.monospacedDigit())
                        Image(systemName: "chevron.right").font(.caption.weight(.bold))
                    }
                    .padding(12)
                    .frame(minHeight: 52)
                    .background(palette.tint, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(PanchaPressStyle())
                .accessibilityLabel("All \(PracticeFamily.allCases.count) puzzles")
            }
        }
    }

    private var practiceList: some View {
        // Equivalent access in compact widths and accessibility text sizes.
        VStack(spacing: 10) {
            ForEach(PracticeFamily.featured) { family in
                FamilyRow(family: family)
            }
        }
    }

    private var banyan: some View {
        VStack(spacing: 15) {
            practiceLeaf(PracticeFamily.featured[0])
            HStack(alignment: .top, spacing: 58) {
                practiceLeaf(PracticeFamily.featured[1])
                practiceLeaf(PracticeFamily.featured[2])
            }
            HStack(alignment: .top, spacing: 62) {
                practiceLeaf(PracticeFamily.featured[3])
                practiceLeaf(PracticeFamily.featured[4])
            }
            Text("Local practice").font(.caption.weight(.semibold))
                .foregroundStyle(palette.gold)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(palette.surface, in: Capsule())
                .padding(.bottom, 12)
        }
        .padding(.top, 16)
        .background { BanyanArtwork(palette: palette).accessibilityHidden(true) }
    }

    private func practiceLeaf(_ family: PracticeFamily) -> some View {
        NavigationLink(value: family) {
            VStack(spacing: 6) {
                Image(systemName: family.symbol)
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(palette.ink)
                    .frame(width: 76, height: 58)
                    .background(palette.surface, in: BanyanLeaf())
                    .overlay { BanyanLeaf().strokeBorder(palette.accent, lineWidth: 1.5) }
                Text(family.name)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 7))
            }
            .frame(maxWidth: 152, minHeight: 44)
        }
        .buttonStyle(PanchaPressStyle())
        .accessibilityLabel(family.name + ", " + family.description)
        .accessibilityHint("Opens local practice")
    }
}

private struct ExplorePracticeView: View {
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }
    var body: some View {
        PracticePage {
            VStack(alignment: .leading, spacing: 12) {
                HubHeading(title: "Explore", subtitle: "Discover India’s puzzle traditions")
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(PracticeTrail.allCases) { trail in
                        HStack(alignment: .top, spacing: 12) {
                            // Each trail remains connected even as the children
                            // wrap or expand at larger text sizes.
                            VStack(spacing: 0) {
                                Image(systemName: trail.families[0].symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(palette.tint, in: Circle())
                                    .overlay { Circle().strokeBorder(palette.line) }
                                Rectangle().fill(palette.gold.opacity(0.45)).frame(width: 2)
                            }
                            .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(trail.name).font(.system(.title2, design: .serif).weight(.semibold))
                                    .accessibilityAddTraits(.isHeader)
                                Divider()
                                ForEach(trail.families) { family in
                                    FamilyRow(family: family, compact: true)
                                    Divider()
                                }
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

private struct CollectionPracticeView: View {
    var body: some View {
        PracticePage {
            VStack(alignment: .leading, spacing: 12) {
                HubHeading(title: "The collection", subtitle: "\(PracticeFamily.allCases.count) playable puzzle families")
                VStack(spacing: 10) {
                    ForEach(PracticeFamily.allCases) { family in
                        FamilyRow(family: family)
                    }
                }
                PanchaRemoveAdsRow()
            }
        }
    }
}

private struct FamilyRow: View {
    let family: PracticeFamily
    var compact = false
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        NavigationLink(value: family) {
            HStack(spacing: 10) {
                Image(systemName: family.symbol)
                    .font(compact ? .body : .title3)
                    .frame(width: compact ? 28 : 44, height: compact ? 28 : 44)
                    .background(compact ? palette.tint : palette.surface, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(family.name).font(.headline)
                    if !compact {
                        Text(family.regionalName).font(.subheadline).foregroundStyle(palette.gold)
                        Text(family.description).font(.caption).foregroundStyle(palette.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(palette.muted).accessibilityHidden(true)
            }
            .padding(.vertical, compact ? 5 : 10)
            .padding(.horizontal, compact ? 0 : 12)
            .frame(minHeight: 44)
            .background(compact ? Color.clear : palette.tint.opacity(0.55),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PanchaPressStyle())
        .accessibilityLabel(family.name + ", " + family.regionalName + ", " + family.description)
        .accessibilityHint("Opens local practice")
    }
}

struct BanyanLeaf: InsettableShape {
    var insetAmount: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY),
                       control: CGPoint(x: r.midX, y: r.minY - r.height * 0.15))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.midY),
                       control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.15))
        p.closeSubpath()
        return p
    }
    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

/// Static decorative vector; no gestures, animation, or inaccessible hit zones.
struct BanyanArtwork: View {
    let palette: PanchaPalette

    var body: some View {
        Canvas { context, size in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * size.width, y: y * size.height)
            }
            let canopy = palette.dark ? Color(red: 0.17, green: 0.29, blue: 0.22) : Color(red: 0.81, green: 0.86, blue: 0.69)
            let undergrowth = palette.dark ? Color(red: 0.23, green: 0.37, blue: 0.27) : Color(red: 0.73, green: 0.80, blue: 0.59)
            let wood = palette.dark ? Color(red: 0.58, green: 0.42, blue: 0.27) : Color(red: 0.56, green: 0.41, blue: 0.25)
            let crowns: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0.26, 0.04, 0.48, 0.29), (0.02, 0.22, 0.40, 0.36),
                (0.58, 0.22, 0.40, 0.36), (0.03, 0.44, 0.40, 0.37),
                (0.57, 0.44, 0.40, 0.37), (0.25, 0.23, 0.50, 0.51)
            ]
            for (x, y, w, h) in crowns {
                let bounds = CGRect(x: x * size.width, y: y * size.height,
                                    width: w * size.width, height: h * size.height)
                context.fill(Path(ellipseIn: bounds), with: .color(canopy))
                context.fill(Path(ellipseIn: bounds.insetBy(dx: bounds.width * 0.12, dy: bounds.height * 0.12)), with: .color(undergrowth))
            }

            func branch(_ start: CGPoint, _ end: CGPoint, _ first: CGPoint, _ second: CGPoint, width: CGFloat) -> Path {
                var path = Path()
                path.move(to: start)
                path.addCurve(to: end, control1: first, control2: second)
                return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }

            let branches = [
                branch(point(0.50, 0.92), point(0.50, 0.13), point(0.49, 0.66), point(0.45, 0.34), width: 22),
                branch(point(0.50, 0.55), point(0.20, 0.40), point(0.33, 0.52), point(0.23, 0.45), width: 12),
                branch(point(0.50, 0.55), point(0.80, 0.40), point(0.65, 0.52), point(0.78, 0.45), width: 12),
                branch(point(0.50, 0.74), point(0.20, 0.68), point(0.37, 0.76), point(0.23, 0.70), width: 10),
                branch(point(0.50, 0.74), point(0.80, 0.68), point(0.65, 0.75), point(0.78, 0.70), width: 10)
            ]
            for path in branches { context.fill(path, with: .color(wood)) }

            // A mature banyan's aerial roots and buttressed base.
            let roots: [CGFloat] = [0.12, 0.27, 0.73, 0.88]
            for x in roots {
                let root = branch(point(x, 0.62), point(x, 0.93), point(x + 0.015, 0.76), point(x - 0.015, 0.85), width: 1.5)
                context.fill(root, with: .color(wood.opacity(0.70)))
                let base = branch(point(0.50, 0.88), point(x, 0.97), point(0.50, 0.94), point(x, 0.92), width: 3)
                context.fill(base, with: .color(wood))
            }
        }
    }
}
