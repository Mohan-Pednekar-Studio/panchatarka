import SwiftUI
import PuzzleMechanics

/// Render committed state only; every visible action flows through the
/// caller's commit callback (daily board or friend challenge). Never enters
/// practice lifecycle.
@MainActor struct DailyBoardRenderer: View {
    let state: LocalDailyFamilyState
    let revision: UInt64
    /// Where pencil notes are kept, and which board they belong to.
    let notesKey: String
    let notesBoard: String
    let disabled: Bool
    var nativeCheckToolbar = false
    let perform: @MainActor (LocalDailyMove) -> Void

    var body: some View {
        switch state {
        case .magic(let x):
            DailyNumbers(size: x.puzzle.size, entries: x.entries, givens: x.puzzle.givens,
                         symbols: x.puzzle.symbols, conflicts: x.conflicts, kind: .magic,
                         goal: "Each line totals \(x.magicTotal)", revision: revision,
                         disabled: disabled || x.solved, notesKey: notesKey, notesBoard: notesBoard, nativeCheckToolbar: nativeCheckToolbar,
                         perform: perform)
        case .pandiagonal(let x):
            DailyNumbers(size: PandiagonalPracticePuzzle.size, entries: x.entries, givens: x.puzzle.givens,
                         symbols: PandiagonalPracticePuzzle.symbols, conflicts: x.conflicts, kind: .pandiagonal,
                         goal: "Each line totals 34", revision: revision,
                         disabled: disabled || x.solved, notesKey: notesKey, notesBoard: notesBoard, nativeCheckToolbar: nativeCheckToolbar,
                         perform: perform)
        case .knight(let x):
            DailyNumbers(size: x.puzzle.size, entries: x.entries, givens: x.puzzle.givens,
                         symbols: x.unused, conflicts: x.conflicts, kind: .knight,
                         goal: "Consecutive numbers connect by a knight’s move", revision: revision,
                         disabled: disabled || x.solved, notesKey: notesKey, notesBoard: notesBoard, nativeCheckToolbar: nativeCheckToolbar,
                         perform: perform)
        case .hunt(let x):
            DailyHuntBoard(game: x, revision: revision, disabled: disabled, perform: perform)
        case .loop(let x):
            DailyLoopBoard(game: x, disabled: disabled, perform: perform)
        case .relay(let x):
            DailyRelayBoard(game: x, disabled: disabled, perform: perform)
        case .mill(let x):
            DailyMillBoard(game: x, disabled: disabled, perform: perform)
        }
    }
}

@MainActor private struct DailyNumbers: View {
    enum Kind: Equatable { case magic, pandiagonal, knight }
    let size: Int
    let entries: [Int?]
    let givens: [Int?]
    let symbols: [Int]
    let conflicts: Set<Int>
    let kind: Kind
    let goal: String
    let revision: UInt64
    let disabled: Bool
    let notesKey: String
    let notesBoard: String
    let nativeCheckToolbar: Bool
    let perform: @MainActor (LocalDailyMove) -> Void
    @State private var selected: Int?
    @State private var chosen: Int?
    @State private var checking = false
    @State private var noteMode = false
    @State private var notes = PanchaNotes(puzzle: "")
    @State private var diagonal: Int?
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text(goal).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                if !nativeCheckToolbar {
                    PanchaHeaderTool(symbol: "checkmark.circle", label: "Check", isOn: checking) {
                        checking.toggle()
                    }.disabled(disabled)
                }
            }
            Text("\(entries.compactMap { $0 }.count) / \(entries.count)")
                .font(.subheadline.monospacedDigit())
            ViewThatFits(in: .horizontal) {
                grid.frame(minWidth: minWidth)
                ScrollView(.horizontal) { grid.frame(minWidth: minWidth) }
            }
            if kind == .pandiagonal {
                Button(diagonal == nil ? "Show wrapping diagonal" : "Next diagonal") {
                    diagonal = diagonal.map { ($0 + 1) % 8 } ?? 0
                }.frame(minHeight: 44).disabled(disabled)
            }
            keypad
            HStack(spacing: 10) {
                eraseTool
                PanchaTool(title: "Notes", symbol: "pencil", isOn: noteMode) { noteMode.toggle() }
                    .disabled(disabled)
            }
            PanchaMoveList { controls }
            if checking {
                Text(conflicts.isEmpty ? "No rule conflicts so far." : "Review the marked squares.")
                    .font(.subheadline)
            }
        }
        .toolbar {
            if nativeCheckToolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    PanchaToolbarCheck(isOn: checking) { checking.toggle() }
                        .disabled(disabled)
                }
            }
        }
        .onChange(of: revision) { _, _ in selected = nil; chosen = nil; checking = false }
        .panchaSelectFeedback(selected)
        .task(id: notesBoard + notesKey) { notes = .load(key: notesKey, puzzle: notesBoard) }
    }

    private var minWidth: CGFloat { CGFloat(size) * 44 + CGFloat(max(0, size - 1)) * 4 + 10 }
    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 4), count: size), spacing: 4) {
            ForEach(entries.indices, id: \.self) { i in cell(i) }
        }.padding(5).background(palette.tint, in: RoundedRectangle(cornerRadius: 12))
    }

    private func wrapped(_ i: Int) -> Bool {
        guard kind == .pandiagonal, let diagonal else { return false }
        return i % 4 == ((diagonal % 4) + (diagonal < 4 ? i / 4 : -(i / 4)) + 4) % 4
    }

    private func cell(_ i: Int) -> some View {
        let given = givens[i] != nil
        let marked = checking && conflicts.contains(i)
        return Button { selectCell(i) } label: {
            ZStack(alignment: .topTrailing) {
                PanchaCellText(value: entries[i], notes: notes[i], bold: given)
                    .frame(maxWidth: .infinity, minHeight: 44).aspectRatio(1, contentMode: .fit)
                    .background(given ? palette.gold.opacity(0.25) : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(
                        selected == i || wrapped(i) ? palette.gold : palette.line,
                        lineWidth: selected == i || wrapped(i) ? 3 : 1) }
                if marked { Image(systemName: "exclamationmark.circle.fill").font(.caption2).padding(2) }
            }
        }.buttonStyle(.plain)
            .disabled(disabled || given)
            .accessibilityLabel("Row \(i / size + 1), column \(i % size + 1), \(PanchaNotes.spoken(entries[i], notes: notes[i]))")
            .accessibilityAddTraits(selected == i ? [.isSelected] : [])
            .accessibilityHint(given ? "Given" : marked ? "Rule conflict" : wrapped(i) ? "Wrapping diagonal" : "Select square")
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack { numberMenu; squareMenu }
            VStack { numberMenu; squareMenu }
        }
    }

    private var numberMenu: some View {
        Menu {
            ForEach(symbols, id: \.self) { value in Button(String(value)) { selectValue(value) } }
        } label: {
                Text("Select number").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || symbols.isEmpty)
    }
    private var squareMenu: some View {
        Menu {
            ForEach(entries.indices.filter { givens[$0] == nil }, id: \.self) { i in
                Button("Row \(i / size + 1), column \(i % size + 1)") { selectCell(i) }
            }
        } label: {
                Text("Select square").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled)
    }
    private var eraseTool: some View {
        PanchaTool(title: "Erase", symbol: "eraser") { if let selected { send(nil, at: selected) } }
            .disabled(disabled || selected == nil)
    }

    private var keypad: some View {
        PanchaNumberPad(symbols: kind == .knight ? Array(1...entries.count) : symbols,
                        used: Set(entries.compactMap { $0 }), chosen: chosen, noteMode: noteMode,
                        disabled: disabled) { selectValue($0) }
    }
    private func selectCell(_ i: Int) {
        selected = i
        if let chosen { send(chosen, at: i) }
    }
    private func selectValue(_ v: Int) {
        chosen = v
        if let selected { send(v, at: selected) } else { PanchaFeel.play(.select) }
    }
    private func send(_ value: Int?, at i: Int) {
        if noteMode, let value {
            if entries[i] == nil { notes.toggle(value, at: i); notes.save(key: notesKey) }
            chosen = nil
            return
        }
        notes.clear(i)
        notes.save(key: notesKey)
        perform(kind == .knight ? .knightEnter(index: i, value: value) : .squareEnter(index: i, value: value))
    }
}

@MainActor private struct DailyHuntBoard: View {
    let game: HuntPracticeState
    let revision: UInt64
    let disabled: Bool
    let perform: @MainActor (LocalDailyMove) -> Void
    @State private var selected: Int?
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 10) {
            Text(game.session.status == .won ? "Capture complete" : game.session.status == .failed ? "Not this one. Tap Undo." : "Capture one more goat").font(.headline)
            Text("\(game.session.remainingHunterTurns) move\(game.session.remainingHunterTurns == 1 ? "" : "s") remaining").font(.subheadline)
            board
            PanchaMoveList {
            Menu {
                ForEach(game.session.board.hunters, id: \.self) { tiger in
                    Button("Tiger at point \(tiger + 1)") { selected = tiger }
                }
            } label: {
                Text("Select tiger").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || game.session.status != .playing)
            if let selected {
                let legal = game.session.legalMoves.filter { $0.from == selected }
                Menu {
                    ForEach(legal.indices, id: \.self) { i in
                        Button("Move to point \(legal[i].to + 1)") { perform(.hunt(from: selected, to: legal[i].to)) }
                    }
                } label: {
                Text("Legal destinations").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || legal.isEmpty)
            }
            }
        }.onChange(of: revision) { _, _ in selected = nil }
        .panchaSelectFeedback(selected)
    }

    private var board: some View {
        GeometryReader { geo in
            let points = Self.points(width: geo.size.width, height: geo.size.height)
            ZStack {
                Canvas { context, _ in
                    var path = Path()
                    for link in HuntPracticeGenerator.links {
                        path.move(to: points[link.from]); path.addLine(to: points[link.to])
                    }
                    context.stroke(path, with: .color(palette.gold), lineWidth: 1.8)
                }.accessibilityHidden(true)
                ForEach(points.indices, id: \.self) { i in point(i, points: points) }
            }
        }.frame(height: 315)
    }

    private func point(_ i: Int, points: [CGPoint]) -> some View {
        let tiger = game.session.board.hunters.contains(i), goat = game.session.board.herd.contains(i)
        let gap = points.indices.filter { $0 != i }.map { hypot(points[$0].x-points[i].x, points[$0].y-points[i].y) }.min() ?? 44
        let width = min(44, max(22, gap - 2))
        let reachable: Bool = selected.map { from in game.session.legalMoves.contains { $0.from == from && $0.to == i } } ?? false
        return Button {
            if tiger { selected = i }
            else if let selected, game.session.legalMoves.contains(where: { $0.from == selected && $0.to == i }) {
                perform(.hunt(from: selected, to: i))
            }
        } label: {
            ZStack {
                Circle().fill(tiger ? Color(red: 0.84, green: 0.64, blue: 0.30) : goat ? Color(red: 0.84, green: 0.90, blue: 0.78) : palette.tint)
                Circle().strokeBorder(selected == i ? palette.alert : palette.gold, lineWidth: selected == i ? 3 : 1.5)
                if reachable { Circle().fill(palette.alert.opacity(0.55)).padding(-5) }
                if tiger || goat {
                    DailyHuntToken(tiger: tiger).foregroundStyle(Color(red: 0.12, green: 0.24, blue: 0.20)).padding(5)
                }
            }
            .frame(width: tiger || goat ? 27 : 12, height: tiger || goat ? 27 : 12)
            .frame(width: width, height: width).contentShape(Rectangle())
        }.buttonStyle(.plain).position(points[i])
            .disabled(disabled || game.session.status != .playing)
            .accessibilityLabel("\(tiger ? "Tiger" : goat ? "Goat" : "Empty"), point \(i + 1)")
            .accessibilityAddTraits(selected == i ? [.isSelected] : [])
    }

    private static func points(width: CGFloat, height: CGFloat) -> [CGPoint] {
        let left: CGFloat = 22, right = max(left, width - 22), top: CGFloat = 22, bottom = max(top, height - 22)
        let mid = (left + right) / 2
        var output = [CGPoint(x: mid, y: top)]
        for (fraction, outer) in [(0.57,true),(0.72,true),(0.86,true),(1.0,false)] {
            let f = CGFloat(fraction), y = top + (bottom-top)*f
            let ray: [CGFloat] = [0.08,0.36,0.64,0.92].map { mid+(left+(right-left)*$0-mid)*f }
            let xs = outer ? [left]+ray+[right] : ray
            output += xs.map { CGPoint(x: $0, y: y) }
        }
        return output
    }
}

@MainActor private struct DailyLoopBoard: View {
    let game: LoopPracticeState
    let disabled: Bool
    let perform: @MainActor (LocalDailyMove) -> Void
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 10) {
            Text("Connect every dot").font(.headline)
            Text("\(game.decided) / \(game.links.count) gaps").font(.subheadline.monospacedDigit())
            board
            PanchaMoveList {
            Menu {
                ForEach(LoopPracticeGenerator.edges.indices.filter { game.editable($0) }, id: \.self) { i in
                    let edge = LoopPracticeGenerator.edges[i]
                    Button("Dot \(edge.from + 1) to \(edge.to + 1)") { perform(.loopCycle(edge: i)) }
                }
            } label: {
                Text("Select gap").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || game.solved)
            }
        }
    }

    private var board: some View {
        GeometryReader { geo in
            let extent = min(geo.size.width,geo.size.height)
            let step = max(0, extent-44)/2
            let origin = CGPoint(x: (geo.size.width-extent)/2+22, y:(geo.size.height-extent)/2+22)
            let dots = (0..<9).map { i in CGPoint(x: origin.x+CGFloat(i%3)*step,y:origin.y+CGFloat(i/3)*step) }
            ZStack {
                if let perimeter = game.boundary {
                    let unit = step/3
                    let vertices = perimeter.map { v in CGPoint(x:origin.x+(CGFloat(v.x)-1.5)*unit,y:origin.y+(CGFloat(v.y)-1.5)*unit) }
                    DailySolvedLoop(points: vertices, radius: unit*0.34)
                        .stroke(palette.gold, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                        .accessibilityLabel("One closed loop")
                } else {
                    edgeLines(dots)
                    ForEach(LoopPracticeGenerator.edges.indices,id:\.self) { i in gap(i, dots: dots) }
                }
                ForEach(dots.indices,id:\.self) { i in dot(i, points: dots) }
            }
        }.aspectRatio(1, contentMode: .fit).padding(10)
    }

    private func edgeLines(_ dots: [CGPoint]) -> some View {
        Canvas { context, _ in
            for (i,e) in LoopPracticeGenerator.edges.enumerated() {
                var path = Path(); path.move(to: dots[e.from]); path.addLine(to: dots[e.to])
                let joined = game.links[i] == true
                context.stroke(path, with: .color(joined ? palette.gold : palette.ink.opacity(0.6)),
                               style: .init(lineWidth: joined ? 4:2, lineCap:.round, dash: game.links[i] == nil ? [5,6]:[]))
                if game.links[i] == false {
                    let m = CGPoint(x:(dots[e.from].x+dots[e.to].x)/2,y:(dots[e.from].y+dots[e.to].y)/2)
                    var cross = Path()
                    cross.move(to:CGPoint(x:m.x-5,y:m.y-5)); cross.addLine(to:CGPoint(x:m.x+5,y:m.y+5))
                    cross.move(to:CGPoint(x:m.x-5,y:m.y+5)); cross.addLine(to:CGPoint(x:m.x+5,y:m.y-5))
                    context.stroke(cross,with:.color(palette.alert),lineWidth:2)
                }
            }
        }.accessibilityHidden(true)
    }

    private func gap(_ i: Int, dots: [CGPoint]) -> some View {
        let e = LoopPracticeGenerator.edges[i], a = dots[e.from], b = dots[e.to]
        let status = game.links[i].map { $0 ? "Joined" : "Separated" } ?? "Unknown"
        return Button { perform(.loopCycle(edge: i)) } label: {
            ZStack {
                Circle().fill(.clear)
                if game.puzzle.fixed[i] != nil { Image(systemName: "lock.fill").font(.caption2).padding(3).background(.thinMaterial,in:Circle()) }
            }.frame(width:44,height:44).contentShape(Rectangle())
        }.buttonStyle(.plain).position(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
            .accessibilityLabel("Gap from dot \(e.from+1) to dot \(e.to+1), \(status)")
            .disabled(disabled || !game.editable(i))
    }

    private func dot(_ i: Int, points: [CGPoint]) -> some View {
        let clue = game.puzzle.clues[i]
        return ZStack {
            Circle().fill(clue != nil ? palette.gold : palette.ink)
            if let clue, !game.solved { Text(String(clue)).font(.headline.monospacedDigit()).foregroundStyle(scheme == .dark ? Color.black : Color.white) }
        }.frame(width: clue == nil || game.solved ? 10 : 35, height: clue == nil || game.solved ? 10 : 35)
            .position(points[i]).accessibilityLabel(clue.map { "Dot \(i+1), \($0) joins" } ?? "Dot \(i+1)")
    }
}

@MainActor private struct DailyRelayBoard: View {
    let game: RelayPracticeState
    let disabled: Bool
    let perform: @MainActor (LocalDailyMove) -> Void
    @Environment(\.colorScheme) private var scheme
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 10) {
            let collected = max(0, game.session.held[0] - game.session.puzzle.held[0])
            let target = game.session.puzzle.target
            Text(game.session.status == .won ? "Seed target reached" : game.session.status == .failed ? "Not this one. Tap Undo." : "Collect \(max(0, target - collected)) more seed\(target - collected == 1 ? "" : "s")").font(.headline)
            Text("\(collected) / \(target) · \(game.session.turnsRemaining) turn\(game.session.turnsRemaining == 1 ? "" : "s")").font(.subheadline.monospacedDigit())
            ProgressView(value: Double(min(collected,target)), total: Double(target)).tint(palette.gold)
            HStack { Text("Opponent"); Spacer(); Text("\(game.session.held[1]) captured") }.font(.subheadline)
            ViewThatFits(in: .horizontal) {
                woodenBoard.frame(minWidth: 348)
                ScrollView(.horizontal) { woodenBoard.frame(minWidth: 348) }
            }
            HStack { Text("Your pits"); Spacer(); Text("\(game.session.held[0]) captured") }.font(.subheadline)
            PanchaMoveList {
            Menu {
                ForEach(game.session.legalPits,id:\.self) { pit in
                    Button("Pit \(pit+1), \(game.session.pits[pit]) seeds") { perform(.relay(pit: pit)) }
                }
            } label: {
                Text("Select pit").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || game.session.legalPits.isEmpty)
            }
        }
    }

    private var woodenBoard: some View {
        VStack(spacing: 18) {
            HStack(spacing: 4) { ForEach(Array((7..<14).reversed()),id:\.self) { cup($0) } }
            Capsule().fill(Color(red:0.76,green:0.55,blue:0.29)).frame(height:1)
            HStack(spacing: 4) { ForEach(0..<7,id:\.self) { cup($0) } }
        }.padding(8).background {
            RoundedRectangle(cornerRadius:18).fill(Color(red:0.50,green:0.31,blue:0.17).gradient)
                .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Color(red:0.87,green:0.65,blue:0.34),lineWidth:2) }
        }
    }

    private func cup(_ pit: Int) -> some View {
        let count = game.session.pits[pit]
        let legal = pit < 7 && game.session.legalPits.contains(pit) && !disabled
        return Button { perform(.relay(pit: pit)) } label: {
            VStack(spacing:4) {
                Circle().fill(Color(red:0.19,green:0.13,blue:0.10).gradient)
                    .overlay { Circle().strokeBorder(legal ? Color(red:0.98,green:0.79,blue:0.38) : Color(red:0.74,green:0.50,blue:0.30),lineWidth:legal ? 2:1) }
                    .overlay { seedDots(count) }
                    .aspectRatio(1,contentMode:.fit)
                Text(String(count)).font(.caption.monospacedDigit().bold()).foregroundStyle(.white)
            }.frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!legal)
            .accessibilityLabel("\(pit<7 ? "Your":"Opponent’s") pit \(pit<7 ? pit+1:14-pit), \(count) seeds")
    }
    private func seedDots(_ count: Int) -> some View {
        GeometryReader { geo in
            let n = min(count,12), r = min(geo.size.width,geo.size.height)*0.26
            ForEach(0..<n,id:\.self) { i in
                let angle = Double(i)*2*Double.pi/Double(max(1,n))
                Ellipse().fill(Color(red:0.93,green:0.76,blue:0.43)).frame(width:5,height:4)
                    .position(x:geo.size.width/2+(n==1 ? 0:CGFloat(cos(angle))*r),
                              y:geo.size.height/2+(n==1 ? 0:CGFloat(sin(angle))*r))
            }
        }.accessibilityHidden(true)
    }
}

@MainActor private struct DailyMillBoard: View {
    let game: MillPracticeState
    let disabled: Bool
    let perform: @MainActor (LocalDailyMove) -> Void
    private let green = Color(red:0.18,green:0.37,blue:0.28)
    private let clay = Color(red:0.68,green:0.33,blue:0.21)
    var body: some View {
        VStack(spacing:10) {
            Text(game.session.status == .won ? "Mill formed" : game.session.status == .failed ? "Not this one. Tap Undo." : "Form a mill in \(game.session.remaining) placement\(game.session.remaining == 1 ? "" : "s")").font(.headline)
            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                ZStack {
                    RoundedRectangle(cornerRadius:18).fill(Color(red:0.82,green:0.72,blue:0.55).gradient)
                    lines(size)
                    if let winning = game.session.completedLine { winner(winning, size: size) }
                    ForEach(0..<24,id:\.self) { p in intersection(p,size:size) }
                }.frame(width:size,height:size)
            }.aspectRatio(1,contentMode:.fit)
            HStack { Label("Your stones",systemImage:"circle.circle"); Spacer(); Label("Opponent",systemImage:"diamond.circle") }
                .font(.subheadline)
            PanchaMoveList {
            Menu {
                ForEach(game.session.legal,id:\.self) { p in Button(pointName(p)) { perform(.mill(point:p)) } }
            } label: {
                Text("Select intersection").frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(disabled || game.session.legal.isEmpty)
            }
        }
    }
    private func pointName(_ p:Int)->String {
        let rings = ["Outer","Middle","Inner"], sites = ["top left","top middle","top right","right middle","bottom right","bottom middle","bottom left","left middle"]
        return "\(rings[p/8]) ring, \(sites[p%8])"
    }
    private func lines(_ size: CGFloat) -> some View {
        Path { path in
            for line in MillPlacementGenerator.lines {
                if let segment = DailyMillGeometry.segment(line,size:size) {
                    path.move(to:segment.start); path.addLine(to:segment.end)
                }
            }
        }.stroke(Color(red:0.44,green:0.34,blue:0.21),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round)).accessibilityHidden(true)
    }

    private func winner(_ line: [Int], size: CGFloat) -> some View {
        Path { path in
            if let segment = DailyMillGeometry.segment(line,size:size) {
                path.move(to:segment.start); path.addLine(to:segment.end)
            }
        }.stroke(Color.yellow,style:StrokeStyle(lineWidth:5,lineCap:.round)).accessibilityHidden(true)
    }

    private func intersection(_ p: Int, size: CGFloat) -> some View {
        let yours = game.session.player.contains(p), theirs = game.session.defender.contains(p)
        let occupied = yours || theirs
        let diameter: CGFloat = occupied ? 26 : 15
        let target: CGFloat = min(44,max(20,(size-44)*0.15))
        let color = yours ? green : theirs ? clay : Color(red:0.90,green:0.82,blue:0.66)
        return Button { perform(.mill(point:p)) } label: {
            stone(yours: yours, theirs: theirs, color: color, diameter: diameter)
                .frame(width:target,height:target).contentShape(Rectangle())
        }.buttonStyle(.plain).position(DailyMillGeometry.location(p,size:size))
            .disabled(disabled || !game.session.legal.contains(p))
            .accessibilityLabel(pointName(p)+", "+(yours ? "your stone" : theirs ? "opponent stone" : "empty"))
    }

    private func stone(yours: Bool, theirs: Bool, color: Color, diameter: CGFloat) -> some View {
        ZStack {
            Circle().fill(color)
            Circle().strokeBorder(Color(red:0.52,green:0.40,blue:0.23),lineWidth:1.5)
            if yours { Circle().strokeBorder(Color.white,lineWidth:1.5).padding(5) }
            if theirs { Image(systemName:"diamond").font(.caption.bold()).foregroundStyle(Color.white) }
        }.frame(width:diameter,height:diameter)
    }
}

private struct DailyHuntToken: Shape {
    let tiger:Bool
    func path(in rect:CGRect)->Path {
        func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint{CGPoint(x:rect.minX+x*rect.width,y:rect.minY+y*rect.height)}
        var p=Path()
        if tiger {
            // Pointed ears, forehead stripe, eyes and muzzle.
            for (a,b,c) in [(pt(0.07,0.34),pt(0.07,0.05),pt(0.35,0.27)),(pt(0.93,0.34),pt(0.93,0.05),pt(0.65,0.27))] {
                p.move(to:a);p.addLine(to:b);p.addLine(to:c);p.closeSubpath()
            }
            p.addRoundedRect(in:CGRect(x:pt(0.42,0.17).x,y:pt(0.42,0.17).y,width:rect.width*0.16,height:rect.height*0.25),cornerSize:CGSize(width:1,height:1))
            for x in [0.20,0.66] {p.addEllipse(in:CGRect(x:pt(x,0.45).x,y:pt(x,0.45).y,width:rect.width*0.15,height:rect.height*0.15))}
            p.addRoundedRect(in:CGRect(x:pt(0.21,0.75).x,y:pt(0.21,0.75).y,width:rect.width*0.58,height:rect.height*0.10),cornerSize:CGSize(width:1,height:1))
        } else {
            p.move(to:pt(0.15,0.1));p.addLine(to:pt(0.4,0.28));p.addLine(to:pt(0.6,0.28));p.addLine(to:pt(0.85,0.1));p.addLine(to:pt(0.77,0.42));p.addLine(to:pt(0.68,0.67));p.addLine(to:pt(0.5,0.95));p.addLine(to:pt(0.32,0.67));p.addLine(to:pt(0.23,0.42));p.closeSubpath()
        }
        return p
    }
}


private struct DailySolvedLoop:Shape{
    let points:[CGPoint]
    let radius:CGFloat
    func path(in rect:CGRect)->Path{
        guard points.count>=3 else{return Path()}
        func toward(_ a:CGPoint,_ b:CGPoint)->CGPoint{
            let dx=b.x-a.x,dy=b.y-a.y,len=hypot(dx,dy)
            guard len>0 else{return a}
            let d=min(radius,len*0.4)/len
            return CGPoint(x:a.x+dx*d,y:a.y+dy*d)
        }
        var p=Path()
        for i in points.indices {
            let a=points[(i+points.count-1)%points.count],b=points[i],c=points[(i+1)%points.count]
            let incoming=toward(b,a),outgoing=toward(b,c)
            if i==0 {p.move(to:incoming)}else{p.addLine(to:incoming)}
            p.addQuadCurve(to:outgoing,control:b)
        }
        p.closeSubpath();return p
    }
}


private enum DailyMillGeometry{
    static func location(_ p:Int,size:CGFloat)->CGPoint{
        let offsets:[(CGFloat,CGFloat)]=[(-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0)]
        let scales:[CGFloat]=[1,0.68,0.36]
        let center:CGFloat=size/2
        let radius:CGFloat=(size-44)/2 * scales[p/8]
        let offset=offsets[p%8]
        let x:CGFloat=center+offset.0*radius
        let y:CGFloat=center+offset.1*radius
        return CGPoint(x:x,y:y)
    }
    static func segment(_ points:[Int],size:CGFloat)->(start:CGPoint,end:CGPoint)?{
        guard let first=points.first else{return nil}
        var start=location(first,size:size)
        var end=start
        for point in points.dropFirst(){
            let current=location(point,size:size)
            if precedes(current,start){start=current}
            if precedes(end,current){end=current}
        }
        return (start,end)
    }
    private static func precedes(_ a:CGPoint,_ b:CGPoint)->Bool{
        if a.x==b.x{return a.y<b.y}
        return a.x<b.x
    }
}

