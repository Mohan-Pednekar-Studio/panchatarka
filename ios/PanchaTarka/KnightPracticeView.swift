import SwiftUI
import PuzzleMechanics

/// Numeric knight's-tour practice inspired by Rudraṭa's attested
/// Turagapada, without claiming that the modern numbered board is historical.
struct KnightPracticeView:View {
    @State private var game:KnightPracticeState?
    @State private var chosen:Int?
    @State private var selectedCell:Int?
    @State private var level:Difficulty = .beginner
    @State private var busy=false
    @State private var failed=false
    @State private var restoreFailed=false
    @State private var checking=false
    @State private var noteMode=false
    @State private var notes=PanchaNotes(puzzle:"")
    @State private var confirmNew=false
    @State private var rules=false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        game.map { "\($0.puzzle.difficulty.rawValue)-\($0.puzzle.seed)" }
    }
    @State private var opened=false
    @State private var generation=UUID()
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .headline) private var scaledCell: CGFloat = 44
    private var forest:Color {Color(red:0.12,green:0.30,blue:0.26)}
    private var gold:Color {scheme == .dark ? Color(red:0.92,green:0.74,blue:0.38):Color(red:0.55,green:0.35,blue:0.08)}
    private var ink:Color {scheme == .dark ? .white:forest}

    var body:some View {
        VStack(spacing:12) {
            PanchaPuzzleHeader(family: .knight) {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules=true }
                    PanchaRestartTool { restart() }
                        .disabled(busy || game.solved || (!game.hasProgress && notes.isEmpty))
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.puzzle.difficulty)
                    }.disabled(busy)
                }
            }
            PanchaDifficultyBar(levels: KnightPracticeState.supported,
                                selected: game?.puzzle.difficulty ?? level,
                                disabled: busy) { if $0 != game?.puzzle.difficulty { propose($0) } }
            if busy {ProgressView("Preparing your puzzle…")}
            if failed {
                Text(restoreFailed ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle yet.").multilineTextAlignment(.center)
                Button("Try another"){propose(level)}.buttonStyle(.bordered).disabled(busy)
            }
            if let game {
                playArea(game)
            }
        }.foregroundStyle(ink)
            .panchaSolvedFeedback(game?.solved)
            .panchaSelectFeedback(selectedCell)
            .task{guard !opened else{return};opened=true;await initialLoad()}
            .onDisappear{generation=UUID()}
            .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
                Button("Start new puzzle",role:.destructive){load(level)}
                Button("Keep playing",role:.cancel){}
            }message:{Text("Your current practice will be replaced only when a new puzzle is ready.")}
            .toolbar {
                if let game {
                    ToolbarItem(placement: .principal) {
                        PanchaClockBar(clock: $clock)
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if !game.solved {
                            PanchaToolbarCheck(isOn: checking) {
                                checking.toggle()
                                if checking, clock.paused { clock.play(at: Date()) }
                            }.disabled(busy)
                        }
                        if PanchaHintTool.isAvailable {
                            PanchaHintTool(next: hint, apply: applyHint)
                                .disabled(game.solved || busy)
                        }
                    }
                }
            }
            .panchaClock($clock, family: .knight, puzzle: boardID,
                         moves: game?.entries, solved: game?.solved == true, restarts: restarts, covered: rules)
            .panchaFirstRules(.knight, isPresented: $rules)
            .sheet(isPresented:$rules){
                NavigationStack{
                    ScrollView{
                        VStack(alignment:.leading,spacing:16){
                            Text("Turagapada — the horse’s tread").font(.title.bold())
                            Text("Fill the numbers from 1 through the number of squares on the board. Every number must appear exactly once, and consecutive numbers must be a knight’s move apart: two squares in one direction and one at right angles. The last number does not have to connect to the first.")
                            Text("Rudraṭa’s ninth-century work on poetics uses a knight’s tour to read verse along a half chessboard. This modern numerical puzzle takes inspiration from that documented tradition, not the original poem’s format.")
                            Text(PracticeFamily.knight.note)
                        }.padding(20)
                    }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){rules=false}}}
                }.presentationDetents([.medium,.large])
            }
    }
    private func boardStatus(_ game: KnightPracticeState) -> some View {
        let goal = game.solved ? "Solved!" : "Connect the knight’s steps"
        let count = Text("\(game.filled) of \(game.puzzle.cellCount) filled")
            .font(.subheadline.monospacedDigit())
            .accessibilityLabel("\(game.filled) of \(game.puzzle.cellCount) squares filled")
        return ViewThatFits(in: .horizontal) {
            HStack {
                Text(goal).font(.headline)
                Spacer(minLength: 8)
                count
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(goal).font(.headline)
                count
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func board(_ game: KnightPracticeState) -> some View {
        let columns = game.puzzle.size
        let regular = PracticeGridMetrics.regular(columns: columns, scaledCell: Double(scaledCell))
        let compact = PracticeGridMetrics.compact(columns: columns, scaledCell: Double(scaledCell))
        // Prefer normal spacing. Tighten only spacing/inset when the proposed
        // view is narrow; never shrink an interactive square below 44pt.
        // Very narrow windows or larger text get an explicitly scrollable board.
        return ViewThatFits(in: .horizontal) {
            boardGrid(game, metrics: regular)
                .frame(minWidth: CGFloat(regular.minimumWidth), idealWidth: CGFloat(regular.minimumWidth))
            boardGrid(game, metrics: compact)
                .frame(minWidth: CGFloat(compact.minimumWidth), idealWidth: CGFloat(compact.minimumWidth))
            VStack(alignment: .leading, spacing: 6) {
                Label("Scroll to see the whole board", systemImage: "arrow.left.and.right")
                    .font(.caption)
                ScrollView(.horizontal) {
                    boardGrid(game, metrics: compact)
                        .frame(width: CGFloat(compact.minimumWidth))
                }
                .scrollIndicators(.visible, axes: .horizontal)
            }
        }
    }

    private func boardGrid(_ game: KnightPracticeState, metrics: PracticeGridMetrics) -> some View {
        let n = game.puzzle.size
        let minimum = CGFloat(metrics.minimumCell)
        let spacing = CGFloat(metrics.spacing)
        let conflicts: Set<Int> = checking ? game.conflicts : []
        let columns = Array(repeating: GridItem(.flexible(minimum: minimum), spacing: spacing), count: n)
        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(0..<game.puzzle.cellCount, id: \.self) { i in
                boardCell(game, index: i, minimum: minimum, conflict: conflicts.contains(i))
            }
        }
        .padding(CGFloat(metrics.inset))
        .background(forest.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    // Keep the grid result builder shallow; cell labels and their decorated
    // SwiftUI types are independently type-checked in KnightBoardCell.
    private func boardCell(_ game: KnightPracticeState, index: Int,
                           minimum: CGFloat, conflict: Bool) -> KnightBoardCell {
        let n = game.puzzle.size
        let given = game.puzzle.givens[index] != nil
        let selected = selectedCell == index
        return KnightBoardCell(value: game.entries[index], notes: notes[index], row: index / n + 1,
                               column: index % n + 1, minimum: minimum,
                               given: given, conflict: conflict, selected: selected,
                               unavailable: given || game.solved || busy,
                               gold: gold, forest: forest) {
            selectedCell = index
            if let chosen { edit(chosen) }
        }
    }
    private func keypad(_ game:KnightPracticeState)->some View{
        VStack(spacing:6){
            Text(selectionContext(game)).font(.subheadline).multilineTextAlignment(.center)
            PanchaNumberPad(symbols:game.puzzle.symbols,used:Set(game.entries.compactMap{$0}),
                            chosen:chosen,noteMode:noteMode,disabled:busy) { select($0) }
            PanchaMoveList {
                Menu("Select number") {
                    ForEach(game.unused,id:\.self){v in Button(String(v)){select(v)}}
                }.frame(minHeight:44).disabled(game.unused.isEmpty || busy)
                Menu("Select square") {
                    ForEach(game.entries.indices.filter{game.editable($0)},id:\.self){i in
                        Button("Row \(i/game.puzzle.size+1), column \(i%game.puzzle.size+1)") {
                            selectedCell=i;if let chosen{edit(chosen)}
                        }
                    }
                }.frame(minHeight:44).disabled(busy || game.solved)
            }
            .disabled(clock.paused)
        }
    }
    private func selectionContext(_ game: KnightPracticeState) -> String {
        if let selectedCell {
            let size = game.puzzle.size
            return "Row \(selectedCell / size + 1), column \(selectedCell % size + 1) selected"
        }
        if let chosen { return "Number \(chosen) selected · tap a square" }
        return "Choose a number or square"
    }

    private func select(_ value:Int){chosen=value;if selectedCell != nil{edit(value)}else{PanchaFeel.play(.select)}}
    private func edit(_ value:Int?){
        guard !busy,let cell=selectedCell,let current=game,current.editable(cell) else{return}
        if noteMode,let value{
            if current.entries[cell]==nil{notes.toggle(value,at:cell);saveNotes()}
            chosen=nil;return
        }
        if value==nil{notes.clear(cell);saveNotes()}
        guard game?.enter(value,at:cell)==true else{return}
        PanchaFeel.play(value == nil ? .clear : .place)
        notes.clear(cell);saveNotes()
        chosen=nil;selectedCell=nil;checking=false;save()
    }
    private static let notesKey=KnightPracticeState.saveKey+".notes"
    private func saveNotes(){notes.save(key:Self.notesKey)}
    private func loadNotes(_ game:KnightPracticeState){
        notes = .load(key:Self.notesKey,puzzle:"\(game.puzzle.difficulty.rawValue)-\(game.puzzle.seed)")
    }
    private func hint()->LocalDailyMove?{
        guard let game else{return nil}
        return PracticeHint.cell(entries:game.entries,solution:game.puzzle.solution,selected:selectedCell,editable:game.editable)
            .map{.knightEnter(index:$0.index,value:$0.value)}
    }
    private func applyHint(_ move:LocalDailyMove){
        guard !busy,case .knightEnter(let index,let value)=move,game?.enter(value,at:index)==true else{return}
        notes.clear(index);saveNotes();chosen=nil;selectedCell=index;checking=false;save()
    }
    private func restart(){
        guard !busy,game != nil else{return}
        game?.restart();restarts += 1;notes.clearAll();saveNotes()
        chosen=nil;selectedCell=nil;checking=false;save()
    }
    private func playArea(_ game: KnightPracticeState) -> some View {
        PanchaSplit {
            boardStatus(game)

            board(game).panchaPaused($clock)
        } second: {
            if game.solved { PanchaSolvedCard(next: { propose(game.puzzle.difficulty) }) }
            if !game.solved {
                keypad(game).disabled(clock.paused)
                Text(checking ? (game.conflicts.isEmpty ? "No rule conflicts so far.":"Review the marked squares.") : "Choose a number and place it on an empty square.")
                    .font(.subheadline).multilineTextAlignment(.center)
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") {
                    if self.game?.undo()==true{checking=false;chosen=nil;selectedCell=nil;save()}
                }.disabled(!game.canUndo || busy || clock.paused)
                PanchaTool(title: "Erase", symbol: "eraser") { edit(nil) }
                    .disabled(selectedCell==nil || busy || clock.paused)
                PanchaTool(title: "Notes", symbol: "pencil", isOn: noteMode) { noteMode.toggle() }
                    .disabled(game.solved || busy || clock.paused)
            }
        }
    }

    private func save(){
        guard let game,let data=try? JSONEncoder().encode(game.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:KnightPracticeState.saveKey)
    }
    private func propose(_ difficulty:Difficulty){
        guard !busy else{return};level=difficulty
        if game?.hasProgress==true || !notes.isEmpty || restoreFailed{confirmNew=true}else{load(difficulty)}
    }
    private func load(_ difficulty:Difficulty){
        level=difficulty;busy=true;failed=false;restoreFailed=false
        let token=UUID();generation=token;let seed=UInt64.random(in:1...UInt64.max)
        Task{@MainActor in
            let candidate=await Task.detached(priority:.userInitiated){KnightPracticeState.generate(difficulty:difficulty,seed:seed)}.value
            guard generation==token else{return};busy=false
            if let candidate{game=candidate;loadNotes(candidate);chosen=nil;selectedCell=nil;checking=false;save()}
            else{failed=true;restoreFailed=game==nil && UserDefaults.standard.data(forKey:KnightPracticeState.saveKey) != nil}
        }
    }
    private func initialLoad()async{
        guard let data=UserDefaults.standard.data(forKey:KnightPracticeState.saveKey) else{load(.beginner);return}
        let token=UUID();generation=token;busy=true
        let restored=await Task.detached(priority:.userInitiated){() -> KnightPracticeState? in
            guard let snapshot=try? JSONDecoder().decode(KnightPracticeState.Snapshot.self,from:data) else{return nil}
            return KnightPracticeState.restore(snapshot)
        }.value
        guard generation==token else{return};busy=false
        if let restored{game=restored;loadNotes(restored);level=restored.puzzle.difficulty}
        else{failed=true;restoreFailed=true}
    }
}


/// Presentation only. Explicit values and smaller view expressions keep
/// Swift's type-checker out of the grid's deeply nested result builder.
private struct KnightBoardCell: View {
    let value: Int?
    let notes: [Int]
    let row: Int
    let column: Int
    let minimum: CGFloat
    let given: Bool
    let conflict: Bool
    let selected: Bool
    let unavailable: Bool
    let gold: Color
    let forest: Color
    let select: () -> Void

    var body: some View {
        Button(action: select) { decoratedTile }
            .buttonStyle(.plain)
            .accessibilityLabel(spokenLabel)
            .accessibilityHint(given ? "Locked clue" : "Select square")
            .accessibilityAddTraits(selected ? [.isSelected] : [])
            .disabled(unavailable)
    }

    private var spokenLabel: String {
        let number: String = PanchaNotes.spoken(value, notes: notes)
        return "Row \(row), column \(column), \(number)"
            + (given ? ", given" : "") + (conflict ? ", rule conflict" : "")
    }

    private var fillColor: Color {
        if given { return gold.opacity(0.28) }
        // Row and column are both one-based, so checkerboard parity is unchanged.
        let shade: Double = (row + column) % 2 == 0 ? 0.06 : 0.11
        return Color.primary.opacity(shade)
    }

    private var tile: some View {
        PanchaCellText(value: value, notes: notes)
            .frame(maxWidth: .infinity, minHeight: minimum)
            .aspectRatio(1, contentMode: .fit)
            .frame(minWidth: minimum, minHeight: minimum)
            .background(fillColor, in: RoundedRectangle(cornerRadius: 7))
    }

    private var borderedTile: some View {
        let color: Color = selected ? gold : forest.opacity(0.36)
        let width: CGFloat = selected ? 3 : 1
        let border = RoundedRectangle(cornerRadius: 7).strokeBorder(color, lineWidth: width)
        return tile.overlay(border)
    }

    private var lockedTile: some View {
        borderedTile.overlay(alignment: .topLeading) { lockBadge }
    }

    private var decoratedTile: some View {
        lockedTile.overlay(alignment: .topTrailing) { conflictBadge }
            .contentShape(Rectangle())
    }

    @ViewBuilder private var lockBadge: some View {
        if given {
            Image(systemName: "lock.fill").font(.caption2)
                .padding(2).accessibilityHidden(true)
        }
    }

    @ViewBuilder private var conflictBadge: some View {
        if conflict {
            Image(systemName: "exclamationmark.circle.fill").font(.caption2)
                .padding(2).accessibilityHidden(true)
        }
    }
}
