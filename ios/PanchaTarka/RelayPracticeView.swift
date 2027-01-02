import SwiftUI
import PuzzleMechanics

/// A local Pallanguzhi-inspired tactical practice. Only actual engine moves
/// are selectable; player inputs are persisted before visual transitions.
struct RelayPracticeView:View {
    @State private var practice:RelayPracticeState?
    @State private var level:Difficulty = .beginner
    @State private var busy=false
    @State private var animating=false
    @State private var display:RelaySowingPracticeSession.Phase?
    @State private var failed=false
    @State private var restoreFailed=false
    @State private var confirmNew=false
    @State private var rules=false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        practice.map { "\($0.session.puzzle.difficulty.rawValue)-\($0.session.puzzle.seed)" }
    }
    @State private var opened=false
    @State private var generation=UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var forest:Color {scheme == .dark ? Color(red:0.12,green:0.25,blue:0.20):Color(red:0.85,green:0.91,blue:0.82)}
    private var ink:Color {scheme == .dark ? .white:Color(red:0.12,green:0.30,blue:0.26)}
    private var gold:Color {scheme == .dark ? Color(red:0.92,green:0.74,blue:0.38):Color(red:0.55,green:0.35,blue:0.08)}
    private var locked:Bool {busy || animating}

    var body:some View {
        VStack(spacing:12) {
            PanchaPuzzleHeader(family: .relay) {
                if let game=practice {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules=true }
                    PanchaRestartTool { restart() }
                        .disabled(locked || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.session.puzzle.difficulty)
                    }.disabled(locked)
                }
            }
            PanchaDifficultyBar(levels: RelaySowingPracticeGenerator.supportedDifficulties,
                                selected: practice?.session.puzzle.difficulty ?? level,
                                disabled: locked) { if $0 != practice?.session.puzzle.difficulty { propose($0) } }
            if busy{ProgressView("Preparing your puzzle…")}
            if failed{
                Text(restoreFailed ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it.":"Could not prepare a puzzle yet.")
                    .font(.subheadline).multilineTextAlignment(.center)
                Button("Try another"){propose(level)}.buttonStyle(.bordered).disabled(locked)
            }
            if let game=practice{
                playArea(game)
            }
        }.foregroundStyle(ink)
            .panchaSolvedFeedback(practice.map { $0.session.status == .won })
            .task{guard !opened else{return};opened=true;await openInitial()}
            .onDisappear{generation=UUID();display=nil;animating=false}
            .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
                Button("Start new puzzle",role:.destructive){load(level)}
                Button("Keep playing",role:.cancel){}
            }message:{Text("Your current practice will be replaced only when a new puzzle is ready.")}
            .toolbar {
                if let practice {
                    ToolbarItem(placement: .principal) {
                        PanchaClockBar(clock: $clock)
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if PanchaHintTool.isAvailable {
                            PanchaHintTool(next: { self.practice?.hint }, apply: applyHint)
                                .disabled(practice.session.status == .won || locked)
                        }
                    }
                }
            }
            .panchaClock($clock, family: .relay, puzzle: boardID,
                         moves: practice?.inputs, solved: practice?.session.status == .won, restarts: restarts, covered: rules)
            .panchaFirstRules(.relay, isPresented: $rules)
            .sheet(isPresented:$rules){
                NavigationStack{
                    ScrollView{
                        VStack(alignment:.leading,spacing:14){
                            Text("Pallanguzhi").font(.title.bold())
                            Text("Choose a nonempty pit in your row. Drop each seed into the next pit along the ring, continuing on the opposite row. After dropping the last seed, lift the seeds in the following pit and relay again. If that pit is empty, collect the seeds in the pit after it and end your turn.")
                            Text("This modern tactical practice starts late in a round. Collect the additional target within the turns shown. The opponent chooses a legal response that makes your next capture as difficult as possible. Some regional games have other capture or refill rules; those are not part of this practice.")
                            Text(PracticeFamily.relay.note)
                        }.padding(20)
                    }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){rules=false}}}
                }.presentationDetents([.medium,.large])
            }
    }

    private func progress(_ game:RelayPracticeState)->some View{
        let shownHeld=display?.held ?? game.session.held
        let collected=max(0,shownHeld[0]-game.session.puzzle.held[0])
        let target=game.session.puzzle.target
        return VStack(alignment:.leading,spacing:8){
            HStack{
                Text("Collect \(max(0, target - collected)) more seed\(target - collected == 1 ? "" : "s")").font(.headline)
                Spacer(minLength:4)
                Text("\(collected)/\(target)").font(.title3.monospacedDigit().bold()).foregroundStyle(gold)
            }
            Text("\(game.session.turnsRemaining) turn\(game.session.turnsRemaining == 1 ? "" : "s") remaining").font(.subheadline)
            ProgressView(value:Double(min(collected,target)),total:Double(target)).tint(gold)
        }.padding(12).background(forest,in:RoundedRectangle(cornerRadius:15))
    }

    private func board(_ game:RelayPracticeState)->some View{
        let pits=display?.pits ?? game.session.pits
        let held=display?.held ?? game.session.held
        return VStack(spacing:8){
            HStack{Text("Opponent").font(.subheadline.bold());Spacer();Text("\(held[1]) captured").font(.subheadline.monospacedDigit())}
            VStack(spacing:22){
                HStack(spacing:4){
                    ForEach(Array((7..<14).reversed()),id:\.self){pit in cup(pit,pits:pits,game:game)}
                }
                Capsule().fill(Color(red:0.76,green:0.55,blue:0.29).opacity(0.65)).frame(height:1)
                    .padding(.horizontal,5).accessibilityHidden(true)
                HStack(spacing:4){
                    ForEach(0..<7,id:\.self){pit in cup(pit,pits:pits,game:game)}
                }
            }.padding(8).background{
                RoundedRectangle(cornerRadius:18)
                    .fill(Color(red:0.50,green:0.31,blue:0.17).gradient)
                    .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(Color(red:0.87,green:0.65,blue:0.34),lineWidth:2))
            }
            HStack{Text("Your pits").font(.subheadline.bold()).foregroundStyle(gold);Spacer();Text("\(held[0]) captured").font(.subheadline.monospacedDigit())}
        }
    }
    private func cup(_ pit:Int,pits:[Int],game:RelayPracticeState)->some View{
        let selectable=pit<7 && game.session.legalPits.contains(pit) && !locked
        let count=pits[pit]
        return Button{play(pit)}label:{
            VStack(spacing:4){
                Circle().fill(Color(red:0.19,green:0.13,blue:0.10).gradient)
                    .overlay(Circle().strokeBorder(selectable ? Color(red:0.98,green:0.79,blue:0.38):Color(red:0.74,green:0.50,blue:0.30),lineWidth:selectable ? 2:1))
                    .overlay{
                        GeometryReader{geo in
                            let n=min(count,12),r=min(geo.size.width,geo.size.height)*0.26
                            ForEach(0..<n,id:\.self){i in
                                let angle=Double(i)*2*Double.pi/Double(max(1,n))
                                Ellipse().fill(Color(red:0.93,green:0.76,blue:0.43))
                                    .frame(width:5,height:4)
                                    .position(x:geo.size.width/2+(n==1 ? 0:CGFloat(cos(angle))*r),
                                              y:geo.size.height/2+(n==1 ? 0:CGFloat(sin(angle))*r))
                            }
                        }.accessibilityHidden(true)
                    }.aspectRatio(1,contentMode:.fit)
                Text(String(count)).font(.caption.monospacedDigit().bold()).foregroundStyle(.white)
            }.frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!selectable)
            .accessibilityLabel("\(pit<7 ? "Your":"Opponent’s") pit \(pit<7 ? pit+1:14-pit), \(count) seeds")
            .accessibilityHint(selectable ? "Sow seeds":"Unavailable")
    }
    private func play(_ pit:Int){
        guard !locked,var next=practice,let transition=next.play(pit:pit) else{return}
        // Save committed root+inputs now. Interruption can never lose a legal
        // player move or leave an opponent phase as writable authoritative state.
        practice=next;save()
        PanchaFeel.play(.move)
        guard !reduceMotion,transition.response != nil else{return}
        let token=UUID();generation=token;animating=true
        withAnimation(.easeInOut(duration:0.25)){display=transition.player}
        Task{@MainActor in
            try? await Task.sleep(for:.milliseconds(420))
            guard generation==token else{return}
            withAnimation(.easeInOut(duration:0.25)){display=transition.response}
            try? await Task.sleep(for:.milliseconds(280))
            guard generation==token else{return}
            display=nil;animating=false
        }
    }
    private func applyHint(_ move:LocalDailyMove){
        guard case .relay(let pit)=move else{return}
        play(pit)
    }
    private func restart(){
        guard !locked,practice != nil else{return}
        practice?.restart();restarts += 1;display=nil;save()
    }
    private func playArea(_ game: RelayPracticeState) -> some View {
        PanchaSplit {
            progress(game)

            board(game).panchaPaused($clock)
        } second: {
            if game.session.status == .playing && !animating {
                Text("Tap a highlighted pit to sow.").font(.headline).multilineTextAlignment(.center)
                Text("Follow the relay around the board.").font(.subheadline).multilineTextAlignment(.center)
                PanchaMoveList {
                    Menu{
                        ForEach(game.session.legalPits,id:\.self){pit in
                            Button("Pit \(pit+1), \(game.session.pits[pit]) seeds"){play(pit)}
                        }
                    }label:{Label("Select pit",systemImage:"hand.point.up.left").frame(minHeight:44)}
                        .disabled(locked)
                }
                .disabled(clock.paused)
            } else if animating {
                Text("Sowing…").font(.subheadline).accessibilityLabel("Sowing move")
            } else if game.session.status == .failed {
                Text("Not this one. Tap Undo.").font(.headline)
            } else {
                PanchaSolvedCard(next: { propose(game.session.puzzle.difficulty) })
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") {
                    guard !locked, var next=practice,next.undo() else{return}
                    practice=next;save()
                }.disabled(locked || !game.canUndo || clock.paused)
            }
        }
    }

    private func save(){
        guard let practice,let data=try? JSONEncoder().encode(practice.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:RelayPracticeState.saveKey)
    }
    private func propose(_ next:Difficulty){
        guard !locked else{return};level=next
        if practice?.hasProgress==true || restoreFailed{confirmNew=true}else{load(next)}
    }
    private func load(_ next:Difficulty){
        level=next;busy=true;failed=false;restoreFailed=false
        let token=UUID();generation=token;let seed=UInt64.random(in:1...UInt64.max)
        Task{@MainActor in
            let candidate=await Task.detached(priority:.userInitiated){RelayPracticeState.generate(difficulty:next,seed:seed)}.value
            guard generation==token else{return};busy=false
            if let candidate{practice=candidate;display=nil;save()}
            else{failed=true;restoreFailed=practice==nil && UserDefaults.standard.data(forKey:RelayPracticeState.saveKey) != nil}
        }
    }
    private func openInitial()async{
        guard let data=UserDefaults.standard.data(forKey:RelayPracticeState.saveKey) else{load(.beginner);return}
        let token=UUID();generation=token;busy=true
        let restored=await Task.detached(priority:.userInitiated){() -> RelayPracticeState? in
            guard let snapshot=try? JSONDecoder().decode(RelayPracticeState.Snapshot.self,from:data) else{return nil}
            return RelayPracticeState.restore(snapshot)
        }.value
        guard generation==token else{return};busy=false
        if let restored{practice=restored;level=restored.session.puzzle.difficulty}
        else{failed=true;restoreFailed=true}
    }
}
