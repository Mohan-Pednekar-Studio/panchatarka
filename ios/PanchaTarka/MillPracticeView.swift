import SwiftUI
import PuzzleMechanics

struct MillPracticeView:View {
    @State private var game:MillPracticeState?
    @State private var difficulty:Difficulty = .beginner
    @State private var loading=false
    @State private var failed=false
    @State private var restoreFailed=false
    @State private var confirmNew=false
    @State private var rules=false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        game.map { "\($0.session.puzzle.difficulty.rawValue)-\($0.session.puzzle.seed)" }
    }
    @State private var opened=false
    @State private var token=UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var ink:Color{scheme == .dark ? .white:Color(red:0.15,green:0.29,blue:0.23)}
    private let green=Color(red:0.18,green:0.37,blue:0.28)
    private let clay=Color(red:0.68,green:0.33,blue:0.21)
    private var gold:Color{scheme == .dark ? Color(red:0.91,green:0.75,blue:0.44):Color(red:0.54,green:0.35,blue:0.11)}
    var body:some View{
        VStack(spacing:12){
            PanchaPuzzleHeader(family: .mill, subtitle: "Nine Men’s Morris · placement tactics") {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules=true }
                    PanchaRestartTool { restart() }
                        .disabled(loading || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        request(game.session.puzzle.difficulty)
                    }.disabled(loading)
                }
            }
            PanchaDifficultyBar(levels: MillPlacementGenerator.supportedDifficulties,
                                selected: game?.session.puzzle.difficulty ?? difficulty,
                                disabled: loading) { if $0 != game?.session.puzzle.difficulty { request($0) } }
            if loading{ProgressView("Preparing your puzzle…")}
            if failed{
                Text(restoreFailed ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it.":"Could not prepare this puzzle yet.").font(.subheadline).multilineTextAlignment(.center)
                Button("Try another"){request(difficulty)}.buttonStyle(.bordered).disabled(loading)
            }
            if let game{
                playArea(game)
            }
        }.foregroundStyle(ink)
            .panchaSolvedFeedback(game.map { $0.session.status == .won })
            .task{guard !opened else{return};opened=true;await reopen()}
            .onDisappear{token=UUID()}
            .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
                Button("Start new puzzle",role:.destructive){load(difficulty)}
                Button("Keep playing",role:.cancel){}
            }message:{Text("Your current practice will be replaced only when a new puzzle is ready.")}
            .toolbar {
                if let game {
                    ToolbarItem(placement: .principal) {
                        PanchaClockBar(clock: $clock)
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if PanchaHintTool.isAvailable {
                            PanchaHintTool(next: { self.game?.hint }, apply: applyHint)
                                .disabled(game.session.status == .won || loading)
                        }
                    }
                }
            }
            .panchaClock($clock, family: .mill, puzzle: boardID,
                         moves: game?.inputs, solved: game?.session.status == .won, restarts: restarts, covered: rules)
            .panchaFirstRules(.mill, isPresented: $rules)
            .sheet(isPresented:$rules){
                NavigationStack{
                    ScrollView{
                        VStack(alignment:.leading,spacing:12){
                            Text("Navakankari").font(.title.bold())
                            Text("Place a stone on an empty intersection. Form three stones along a single complete marked side of a square or along a connecting spoke. Diagonal lines do not count.")
                            Text("The starting positions are reachable during the placement phase. In this practice, form a new mill within the placements shown. After an unsuccessful first placement, the opponent places a stone and may remove one of yours if it forms a mill. A protected stone is removed only when no unprotected stone remains. The game ends at your first new mill, not a complete match.")
                            Text(PracticeFamily.mill.note)
                        }.padding(20)
                    }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){rules=false}}}
                }.presentationDetents([.medium,.large])
            }
    }
    private func pointName(_ p:Int)->String{
        let rings=["Outer","Middle","Inner"],sites=["top left","top middle","top right","right middle","bottom right","bottom middle","bottom left","left middle"]
        return "\(rings[p/8]) ring, \(sites[p%8])"
    }
    private func board(_ state:MillPracticeState)->some View{
        GeometryReader{geo in
            let size:CGFloat=min(geo.size.width,geo.size.height)
            boardContent(state,size:size)
        }.aspectRatio(1,contentMode:.fit)
    }
    private func boardContent(_ state:MillPracticeState,size:CGFloat)->some View{
        ZStack{
            RoundedRectangle(cornerRadius:18).fill(Color(red:0.82,green:0.72,blue:0.55).gradient)
            boardLines(size:size)
            if let winning=state.session.completedLine{
                winningLine(winning,size:size)
            }
            ForEach(0..<24,id:\.self){p in
                intersection(p,state:state,size:size)
            }
        }.frame(width:size,height:size)
    }
    private func boardLines(size:CGFloat)->some View{
        let path=Path{path in
            for line in MillPlacementGenerator.lines{
                guard line.count==3,let segment=MillBoardGeometry.segment(line,size:size) else{continue}
                path.move(to:segment.start)
                path.addLine(to:segment.end)
            }
        }
        let style=StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round)
        return path.stroke(Color(red:0.44,green:0.34,blue:0.21),style:style).accessibilityHidden(true)
    }
    private func winningLine(_ winning:[Int],size:CGFloat)->some View{
        let path=Path{path in
            if let segment=MillBoardGeometry.segment(winning,size:size){
                path.move(to:segment.start)
                path.addLine(to:segment.end)
            }
        }
        let style=StrokeStyle(lineWidth:5,lineCap:.round)
        return path.stroke(Color.yellow,style:style).accessibilityHidden(true)
    }
    private func intersection(_ p:Int,state:MillPracticeState,size:CGFloat)->some View{
        let yours=state.session.player.contains(p)
        let theirs=state.session.defender.contains(p)
        let legal=state.session.legal.contains(p) && !loading
        let target:CGFloat=min(44,max(20,(size-44)*0.15))
        let position=MillBoardGeometry.location(p,size:size)
        let stoneName=yours ? "your stone" : (theirs ? "opponent stone" : "empty")
        let label=pointName(p)+", "+stoneName
        return Button{place(p)}label:{
            intersectionArtwork(yours:yours,theirs:theirs)
                .frame(width:target,height:target)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).position(position)
            .disabled(!legal).accessibilityLabel(label)
    }
    private func intersectionArtwork(yours:Bool,theirs:Bool)->some View{
        let occupied=yours || theirs
        let fill:Color=yours ? green : (theirs ? clay : Color(red:0.90,green:0.82,blue:0.66))
        let border:Color=occupied ? Color(red:0.98,green:0.87,blue:0.67) : Color(red:0.52,green:0.40,blue:0.23)
        let diameter:CGFloat=occupied ? 26 : 15
        return ZStack{
            Circle().fill(fill)
            Circle().strokeBorder(border,lineWidth:1.5)
            if yours{Circle().strokeBorder(Color.white.opacity(0.85),lineWidth:1.5).padding(5)}
            if theirs{Image(systemName:"diamond").font(.caption.bold()).foregroundStyle(Color.white.opacity(0.85))}
        }.frame(width:diameter,height:diameter)
    }
    private func place(_ point:Int){
        guard !loading,var next=game,next.play(point:point) != nil else{return}
        if reduceMotion{game=next}else{withAnimation(.easeInOut(duration:0.22)){game=next}}
        save()
        PanchaFeel.play(.move)
    }
    private func applyHint(_ move:LocalDailyMove){
        guard case .mill(let point)=move else{return}
        place(point)
    }
    private func restart(){
        guard !loading,game != nil else{return}
        game?.restart();restarts += 1;save()
    }
    private func playArea(_ game: MillPracticeState) -> some View {
        PanchaSplit {
            PanchaStatusCard(title: game.session.status == .won ? "Solved!" : game.session.status == .failed ? "No mill formed" : "Form a mill",
                             detail: "\(game.session.remaining) placement\(game.session.remaining == 1 ? "" : "s") left")

            board(game).panchaPaused($clock)
        } second: {
            if game.session.status == .won { PanchaSolvedCard(next: { request(game.session.puzzle.difficulty) }) }
            HStack{Label("Your stones",systemImage:"circle.circle").foregroundStyle(gold);Spacer();Label("Opponent",systemImage:"diamond.circle")}.font(.subheadline)
            if game.session.status == .playing {
                Text("Your turn · place a stone").font(.headline)
                PanchaMoveList {
                    Menu{
                        ForEach(game.session.legal,id:\.self){p in
                            Button(pointName(p)){place(p)}
                        }
                    }label:{Label("Select intersection",systemImage:"hand.point.up.left").frame(minHeight:44)}
                        .disabled(loading)
                }
                .disabled(clock.paused)
            }else if game.session.status == .failed{
                Text("Not this one. Tap Undo.").font(.headline)
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") {
                    guard var next=self.game,next.undo() else{return};self.game=next;save()
                }.disabled(!game.canUndo || loading || clock.paused)
            }
        }
    }

    private func save(){
        guard let game,let data=try? JSONEncoder().encode(game.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:MillPracticeState.saveKey)
    }
    private func request(_ next:Difficulty){
        guard !loading else{return};difficulty=next
        if game?.hasProgress==true || restoreFailed{confirmNew=true}else{load(next)}
    }
    private func load(_ next:Difficulty){
        difficulty=next;loading=true;failed=false;restoreFailed=false
        let id=UUID(),seed=UInt64.random(in:1...UInt64.max);token=id
        Task{@MainActor in
            let candidate=await Task.detached(priority:.userInitiated){MillPracticeState.generate(difficulty:next,seed:seed)}.value
            guard token==id else{return};loading=false
            if let candidate{game=candidate;save()}else{failed=true;restoreFailed=game==nil && UserDefaults.standard.data(forKey:MillPracticeState.saveKey) != nil}
        }
    }
    private func reopen()async{
        guard let data=UserDefaults.standard.data(forKey:MillPracticeState.saveKey) else{load(.beginner);return}
        let id=UUID();token=id;loading=true
        let restored=await Task.detached(priority:.userInitiated){() -> MillPracticeState? in
            guard let s=try? JSONDecoder().decode(MillPracticeState.Snapshot.self,from:data) else{return nil}
            return MillPracticeState.restore(s)
        }.value
        guard token==id else{return};loading=false
        if let restored{game=restored;difficulty=restored.session.puzzle.difficulty}else{failed=true;restoreFailed=true}
    }
}

private enum MillBoardGeometry{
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
