import SwiftUI
import PuzzleMechanics

/// Modern restricted one-boundary adaptation inspired by Pulli Kolam.
/// Only genuine solved state unlocks the traced perimeter.
struct LoopPracticeView:View {
    @State private var game:LoopPracticeState?
    @State private var level:Difficulty = .beginner
    @State private var pending=false
    @State private var failed=false
    @State private var brokenSave=false
    @State private var confirmNew=false
    @State private var showRules=false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        game.map { "\($0.puzzle.difficulty.rawValue)-\($0.puzzle.seed)" }
    }
    @State private var opened=false
    @State private var generation=UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var ink:Color {scheme == .dark ? .white : Color(red:0.13,green:0.29,blue:0.22)}
    private var gold:Color {scheme == .dark ? Color(red:0.91,green:0.72,blue:0.37) : Color(red:0.54,green:0.34,blue:0.10)}
    private var muted:Color {ink.opacity(0.60)}

    var body:some View {
        VStack(spacing:12){
            PanchaPuzzleHeader(family: .loop, title: "Pulli Kolam-inspired") {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules=true }
                    PanchaRestartTool { restart() }
                        .disabled(pending || game.solved || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.puzzle.difficulty)
                    }.disabled(pending)
                }
            }
            PanchaDifficultyBar(levels: LoopPracticeGenerator.supportedDifficulties,
                                selected: game?.puzzle.difficulty ?? level,
                                disabled: pending) { propose($0) }
            if pending {ProgressView("Preparing your puzzle…")}
            if failed {
                Text(brokenSave ? "Your saved practice could not be opened. Start a new puzzle only to replace it." : "Could not prepare a puzzle yet.")
                    .multilineTextAlignment(.center)
                Button("Try another"){propose(level)}.buttonStyle(.bordered).disabled(pending)
            }
            if let game {
                playArea(game)
            }
        }
        .foregroundStyle(ink)
        .panchaSolvedFeedback(game?.solved)
        .task {
            guard !opened else{return};opened=true;await initialLoad()
        }
        .onDisappear { generation=UUID() }
        .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
            Button("Start new puzzle",role:.destructive){load(level)}
            Button("Keep playing",role:.cancel){}
        }message:{Text("Your board will be replaced only when a new puzzle is ready.")}
        .toolbar {
            if let game {
                ToolbarItem(placement: .principal) {
                    PanchaClockBar(clock: $clock)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if PanchaHintTool.isAvailable {
                        PanchaHintTool(next: { self.game?.hint }, apply: applyHint)
                            .disabled(game.solved || pending)
                    }
                }
            }
        }
        .panchaClock($clock, family: .loop, puzzle: boardID,
                     moves: game?.links, solved: game?.solved == true, restarts: restarts, covered: showRules)
        .panchaFirstRules(.loop, isPresented: $showRules)
        .sheet(isPresented:$showRules){
            NavigationStack{
                ScrollView{
                    VStack(alignment:.leading,spacing:14){
                        Text("Single-loop practice").font(.title.bold())
                        Text("Every dot must belong to one connected pattern, without a cycle. A numbered dot says how many joins touch it. Some gaps are fixed. Tap an editable gap to cycle between joined, separated and undecided.")
                        Text("Complete all gaps. The perimeter around your network creates one closed noncrossing loop. This is a modern restricted puzzle inspired by the South Indian art form, not a claim that the numbered rules are traditional.")
                    }.padding(20)
                }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){showRules=false}}}
            }.presentationDetents([.medium,.large])
        }
    }

    private func board(_ state:LoopPracticeState)->some View {
        GeometryReader{geo in
            let extent=min(geo.size.width,geo.size.height)
            let pad:CGFloat=22
            let step=(extent-2*pad)/2
            let origin=CGPoint(x:(geo.size.width-extent)/2+pad,y:(geo.size.height-extent)/2+pad)
            let dots=(0..<9).map{i in CGPoint(x:origin.x+CGFloat(i%3)*step,y:origin.y+CGFloat(i/3)*step)}
            ZStack {
                if let perimeter=state.boundary {
                    // Rounded corners represent the exact solved polyomino
                    // boundary; no new crossings or fabricated loop.
                    let unit=step/3
                    let vertices=perimeter.map{v in CGPoint(x:origin.x+(CGFloat(v.x)-1.5)*unit,y:origin.y+(CGFloat(v.y)-1.5)*unit)}
                    SolvedLoop(points:vertices,radius:unit*0.34)
                        .stroke(gold,style:StrokeStyle(lineWidth:4,lineCap:.round,lineJoin:.round))
                        .transition(reduceMotion ? .identity:.opacity)
                        .accessibilityLabel("One closed loop")
                } else {
                    Canvas{context,_ in
                        for (i,e) in LoopPracticeGenerator.edges.enumerated(){
                            var path=Path();path.move(to:dots[e.from]);path.addLine(to:dots[e.to])
                            let joined=state.links[i]==true
                            context.stroke(path,with:.color(joined ? gold:muted),style:.init(lineWidth:joined ? 4:2,lineCap:.round,dash:state.links[i]==nil ? [5,6]:[]))
                            if state.links[i]==false {
                                let m=CGPoint(x:(dots[e.from].x+dots[e.to].x)/2,y:(dots[e.from].y+dots[e.to].y)/2)
                                var cross=Path()
                                cross.move(to:CGPoint(x:m.x-5,y:m.y-5));cross.addLine(to:CGPoint(x:m.x+5,y:m.y+5))
                                cross.move(to:CGPoint(x:m.x+5,y:m.y-5));cross.addLine(to:CGPoint(x:m.x-5,y:m.y+5))
                                context.stroke(cross,with:.color(PanchaPalette(scheme).alert),lineWidth:2)
                            }
                        }
                    }.accessibilityHidden(true)
                    ForEach(LoopPracticeGenerator.edges.indices,id:\.self){i in
                        let e=LoopPracticeGenerator.edges[i],a=dots[e.from],b=dots[e.to]
                        let status=state.links[i].map{$0 ? "Joined":"Separated"} ?? "Unknown"
                        Button {cycle(i)} label:{
                            ZStack {
                                Circle().fill(.clear)
                                if state.puzzle.fixed[i] != nil {
                                    Image(systemName:"lock.fill").font(.caption2).padding(3)
                                        .background(.thinMaterial,in:Circle())
                                }
                            }.frame(width:44,height:44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .position(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
                            .accessibilityLabel("Gap from dot \(e.from+1) to dot \(e.to+1), \(status)")
                            .accessibilityHint(state.puzzle.fixed[i] != nil ? "Given":"Cycles joined, separated, unknown")
                            .disabled(pending || !state.editable(i))
                    }
                }
                ForEach(dots.indices,id:\.self){i in
                    let clue=state.puzzle.clues[i]
                    if state.solved {
                        Circle().fill(gold).frame(width:8,height:8).position(dots[i]).accessibilityHidden(true)
                    } else {
                        ZStack {
                            Circle().fill(clue != nil ? gold:ink)
                            if let clue {Text(String(clue)).font(.headline.monospacedDigit()).foregroundStyle(scheme == .dark ? Color.black:Color.white)}
                        }.frame(width:clue==nil ? 10:35,height:clue==nil ? 10:35)
                            .position(dots[i])
                            .accessibilityLabel(clue.map{"Dot \(i+1), \($0) joins"} ?? "Dot \(i+1)")
                    }
                }
            }.animation(reduceMotion ? nil:.easeInOut(duration:0.35),value:state.solved)
        }.aspectRatio(1,contentMode:.fit).padding(10)
    }
    private func cycle(_ i:Int) {
        guard !pending,game?.cycle(at:i)==true else{return}
        save()
        PanchaFeel.play(.place)
    }
    private func applyHint(_ move:LocalDailyMove){
        guard !pending,case .loopSet(let edge,let value)=move,game?.set(value,at:edge)==true else{return}
        save()
    }
    private func editUndo() {
        guard !pending,game?.undo()==true else{return}
        save()
    }
    private func restart() {
        guard !pending, game != nil else { return }
        game?.restart();restarts += 1
        save()
    }
    private func playArea(_ game: LoopPracticeState) -> some View {
        PanchaSplit {
            HStack {
                Text(game.solved ? "Your completed loop":"Join the dots").font(.headline)
                Spacer()
                if !game.solved {Text("\(game.decided)/\(game.links.count) gaps").monospacedDigit()}
            }

            board(game).panchaPaused($clock)
        } second: {
            Text(game.solved ? "One connected network, with one closed perimeter." : "Each number tells you how many joins touch that dot. Tap a gap to join, separate or leave it unknown.")
                .font(.subheadline).multilineTextAlignment(.center)
            if game.solved {
                PanchaSolvedCard(next: { propose(game.puzzle.difficulty) })
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { editUndo() }
                    .disabled(!game.canUndo || pending || clock.paused)
            }
        }
    }

    private func save(){
        guard let game,let data=try? JSONEncoder().encode(game.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:LoopPracticeState.saveKey)
    }
    private func propose(_ difficulty:Difficulty){
        guard !pending else{return};level=difficulty
        if (game?.hasProgress==true && game?.solved != true) || brokenSave{confirmNew=true}
        else{load(difficulty)}
    }
    private func load(_ difficulty:Difficulty){
        level=difficulty;pending=true;failed=false;brokenSave=false
        let token=UUID();generation=token;let seed=UInt64.random(in:1...UInt64.max)
        Task{@MainActor in
            let candidate=await Task.detached(priority:.userInitiated){LoopPracticeState.generate(difficulty:difficulty,seed:seed)}.value
            guard generation==token else{return};pending=false
            if let candidate {game=candidate;save()}
            else{failed=true;brokenSave=game==nil && UserDefaults.standard.data(forKey:LoopPracticeState.saveKey) != nil}
        }
    }
    private func initialLoad()async{
        guard let data=UserDefaults.standard.data(forKey:LoopPracticeState.saveKey) else{load(.beginner);return}
        let token=UUID();generation=token;pending=true
        let restored=await Task.detached(priority:.userInitiated){() -> LoopPracticeState? in
            guard let snapshot=try? JSONDecoder().decode(LoopPracticeState.Snapshot.self,from:data) else{return nil}
            return LoopPracticeState.restore(snapshot)
        }.value
        guard generation==token else{return};pending=false
        if let restored {game=restored;level=restored.puzzle.difficulty}
        else{failed=true;brokenSave=true}
    }
}

/// Convert the cyclic exact unit-edge polygon into a rounded stroke.
private struct SolvedLoop:Shape{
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
