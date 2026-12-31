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
    @State private var confirmNew=false
    @State private var rules=false
    @State private var opened=false
    @State private var generation=UUID()
    @Environment(\.colorScheme) private var scheme
    private var forest:Color {Color(red:0.12,green:0.30,blue:0.26)}
    private var gold:Color {scheme == .dark ? Color(red:0.92,green:0.74,blue:0.38):Color(red:0.55,green:0.35,blue:0.08)}
    private var ink:Color {scheme == .dark ? .white:forest}

    var body:some View {
        VStack(spacing:12) {
            PanchaPuzzleHeader(family: .knight) {
                if let game {
                    if !game.solved {
                        PanchaHeaderTool(symbol: "checkmark.circle", label: "Check", isOn: checking) {
                            checking.toggle()
                        }.disabled(busy)
                    }
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules=true }
                    PanchaHeaderTool(symbol: "arrow.clockwise", label: "New puzzle") {
                        propose(game.puzzle.difficulty)
                    }.disabled(busy)
                }
            }
            Menu {
                ForEach(KnightPracticeState.supported){difficulty in
                    Button(label(difficulty)){if difficulty != game?.puzzle.difficulty{propose(difficulty)}}
                }
            }label:{
                Label(label(game?.puzzle.difficulty ?? level),systemImage:"chevron.down")
                    .frame(minHeight:44)
            }.buttonStyle(.bordered).disabled(busy)
            if busy {ProgressView("Preparing your puzzle…")}
            if failed {
                Text(restoreFailed ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle yet.").multilineTextAlignment(.center)
                Button("Try another"){propose(level)}.buttonStyle(.bordered).disabled(busy)
            }
            if let game {
                HStack {
                    Text(game.solved ? "Solved!":"Connect the knight’s steps").font(.headline)
                    Spacer()
                    Text("\(game.filled)/\(game.puzzle.cellCount)").font(.subheadline.monospacedDigit())
                }
                board(game)
                if game.solved { PanchaSolvedCard(next: { propose(game.puzzle.difficulty) }) }
                if !game.solved {
                    keypad(game)
                    Text(checking ? (game.conflicts.isEmpty ? "No rule conflicts so far.":"Review the marked squares.") : "Choose a number and place it on an empty square.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                HStack(spacing: 10) {
                    PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") {
                        if self.game?.undo()==true{checking=false;chosen=nil;selectedCell=nil;save()}
                    }.disabled(!game.canUndo || busy)
                    PanchaTool(title: "Erase", symbol: "eraser") { edit(nil) }
                        .disabled(selectedCell==nil || busy)
                }
            }
        }.foregroundStyle(ink)
            .sensoryFeedback(.impact(weight: .light), trigger: game?.filled)
            .panchaSolvedFeedback(game?.solved)
            .task{guard !opened else{return};opened=true;await initialLoad()}
            .onDisappear{generation=UUID()}
            .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
                Button("Start new puzzle",role:.destructive){load(level)}
                Button("Keep playing",role:.cancel){}
            }message:{Text("Your current practice will be replaced only when a new puzzle is ready.")}
            .sheet(isPresented:$rules){
                NavigationStack{
                    ScrollView{
                        VStack(alignment:.leading,spacing:16){
                            Text("Turagapada — the horse’s tread").font(.title.bold())
                            Text("Fill the numbers from 1 through the number of squares on the board. Every number must appear exactly once, and consecutive numbers must be a knight’s move apart: two squares in one direction and one at right angles. The last number does not have to connect to the first.")
                            Text("Rudraṭa’s ninth-century work on poetics uses a knight’s tour to read verse along a half chessboard. This modern numerical puzzle takes inspiration from that documented tradition, not the original poem’s format.")
                        }.padding(20)
                    }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){rules=false}}}
                }.presentationDetents([.medium,.large])
            }
    }
    private func label(_ difficulty:Difficulty)->String{
        switch difficulty {case .beginner:"Beginner";case .easy:"Easy";case .medium:"Medium";case .hard:"Hard";case .expert:"Expert"}
    }
    private func board(_ game:KnightPracticeState)->some View {
        let n=game.puzzle.size
        let conflicts=checking ? game.conflicts:[]
        return LazyVGrid(columns:Array(repeating:GridItem(.flexible(minimum:0),spacing:3),count:n),spacing:3){
            ForEach(0..<game.puzzle.cellCount,id:\.self){i in
                let given=game.puzzle.givens[i] != nil
                Button {
                    selectedCell=i
                    if let chosen { edit(chosen) }
                }label:{
                    ZStack(alignment:.topTrailing){
                        Text(game.entries[i].map(String.init) ?? " ")
                            .font(.headline.monospacedDigit()).frame(maxWidth:.infinity,minHeight:32)
                            .aspectRatio(1,contentMode:.fit)
                            .background(given ? gold.opacity(0.28):Color.primary.opacity((i/n+i%n)%2==0 ? 0.06:0.11),in:RoundedRectangle(cornerRadius:7))
                            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(selectedCell==i ? gold:forest.opacity(0.36),lineWidth:selectedCell==i ? 3:1))
                        if conflicts.contains(i){Image(systemName:"exclamationmark.circle.fill").font(.caption2).padding(2)}
                    }
                }.buttonStyle(.plain)
                    .accessibilityLabel("Row \(i/n+1), column \(i%n+1), \(game.entries[i].map(String.init) ?? "empty")")
                    .accessibilityHint(given ? "Given":conflicts.contains(i) ? "Rule conflict":"Select square")
                    .accessibilityAddTraits(selectedCell==i ? [.isSelected]:[])
                    .disabled(given || game.solved || busy)
            }
        }.padding(6).background(forest.opacity(0.12),in:RoundedRectangle(cornerRadius:12))
    }
    private func keypad(_ game:KnightPracticeState)->some View{
        VStack(spacing:4){
            VStack(alignment:.leading,spacing:0){
                Text(chosen.map{"Selected: \($0)"} ?? "Choose a number").font(.subheadline)
                HStack{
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
                Spacer(minLength:0)
                }
            }
            ScrollView(.horizontal,showsIndicators:true){
                LazyHGrid(rows:[GridItem(.fixed(44)),GridItem(.fixed(44))],spacing:7){
                    ForEach(game.unused,id:\.self){v in
                        Button{select(v)}label:{
                            Text(String(v)).font(.headline.monospacedDigit())
                                .frame(width:44,height:44).background(chosen==v ? gold.opacity(0.3):Color.clear,in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.bordered).accessibilityLabel("Choose \(v)")
                            .accessibilityAddTraits(chosen==v ? [.isSelected]:[])
                    }
                }
            }.frame(height:95)
        }
    }
    private func select(_ value:Int){chosen=value;if selectedCell != nil{edit(value)}}
    private func edit(_ value:Int?){
        guard !busy,let cell=selectedCell,game?.enter(value,at:cell)==true else{return}
        chosen=nil;selectedCell=nil;checking=false;save()
    }
    private func save(){
        guard let game,let data=try? JSONEncoder().encode(game.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:KnightPracticeState.saveKey)
    }
    private func propose(_ difficulty:Difficulty){
        guard !busy else{return};level=difficulty
        if game?.hasProgress==true || restoreFailed{confirmNew=true}else{load(difficulty)}
    }
    private func load(_ difficulty:Difficulty){
        level=difficulty;busy=true;failed=false;restoreFailed=false
        let token=UUID();generation=token;let seed=UInt64.random(in:1...UInt64.max)
        Task{@MainActor in
            let candidate=await Task.detached(priority:.userInitiated){KnightPracticeState.generate(difficulty:difficulty,seed:seed)}.value
            guard generation==token else{return};busy=false
            if let candidate{game=candidate;chosen=nil;selectedCell=nil;checking=false;save()}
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
        if let restored{game=restored;level=restored.puzzle.difficulty}
        else{failed=true;restoreFailed=true}
    }
}
