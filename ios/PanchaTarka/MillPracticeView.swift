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
            Text("Navakankari").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("ಸಾಲು ಮನೆ ಆಟ").font(.headline).foregroundStyle(gold)
            Text("Nine Men’s Morris · placement tactics").font(.subheadline).multilineTextAlignment(.center)
            HStack{
                ForEach(MillPlacementGenerator.supportedDifficulties){level in
                    Button{if level != game?.session.puzzle.difficulty{request(level)}}label:{
                        Text(level == .beginner ? "Beginner":"Easy").frame(maxWidth:.infinity,minHeight:44)
                    }.buttonStyle(.bordered).disabled(loading)
                        .accessibilityAddTraits(level == (game?.session.puzzle.difficulty ?? difficulty) ? [.isSelected]:[])
                }
            }
            if loading{ProgressView("Preparing your puzzle…")}
            if failed{
                Text(restoreFailed ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it.":"Could not prepare this puzzle yet.").font(.subheadline).multilineTextAlignment(.center)
                Button("Try another"){request(difficulty)}.buttonStyle(.bordered).disabled(loading)
            }
            if let game{
                VStack(alignment:.leading,spacing:4){
                    Text(game.session.status == .won ? "Solved!" : game.session.status == .failed ? "No mill formed" : "Form a mill in \(game.session.remaining) placement\(game.session.remaining == 1 ? "" : "s")").font(.headline)
                    Text("Three stones in one connected line").font(.subheadline)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
                    .background(green.opacity(scheme == .dark ? 0.5:0.14),in:RoundedRectangle(cornerRadius:16))
                board(game)
                HStack{Label("Your stones",systemImage:"circle.circle").foregroundStyle(gold);Spacer();Label("Opponent",systemImage:"diamond.circle")}.font(.subheadline)
                if game.session.status == .playing {
                    Text("Your turn · place a stone").font(.headline)
                    Menu{
                        ForEach(game.session.legal,id:\.self){p in
                            Button(pointName(p)){place(p)}
                        }
                    }label:{Label("Select intersection",systemImage:"hand.point.up.left").frame(minHeight:44)}
                        .disabled(loading)
                }else if game.session.status == .failed{
                    Text("Try a different opening.").font(.headline)
                }
                ViewThatFits(in:.horizontal){
                    HStack{ruleButton;undoButton(game);newButton(game)}
                    VStack{HStack{ruleButton;undoButton(game)};newButton(game)}
                }.buttonStyle(.bordered)
            }
        }.foregroundStyle(ink)
            .task{guard !opened else{return};opened=true;await reopen()}
            .onDisappear{token=UUID()}
            .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible){
                Button("Start new puzzle",role:.destructive){load(difficulty)}
                Button("Keep playing",role:.cancel){}
            }message:{Text("Your current practice will be replaced only when a new puzzle is ready.")}
            .sheet(isPresented:$rules){
                NavigationStack{
                    ScrollView{
                        VStack(alignment:.leading,spacing:12){
                            Text("Navakankari").font(.title.bold())
                            Text("Place a stone on an empty intersection. Form three stones along a single complete marked side of a square or along a connecting spoke. Diagonal lines do not count.")
                            Text("The starting positions are reachable during the placement phase. In this practice, form a new mill in one or two placements. After an unsuccessful first placement, the opponent places a stone and may remove one of yours if it forms a mill. A protected stone is removed only when no unprotected stone remains. The game ends at your first new mill, not a complete match.")
                        }.padding(20)
                    }.navigationTitle("Rules").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){rules=false}}}
                }.presentationDetents([.medium,.large])
            }
    }
    private func location(_ p:Int,size:CGFloat)->CGPoint{
        let offsets:[(CGFloat,CGFloat)]=[(-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0)]
        let radius=(size-44)/2 * [CGFloat(1),0.68,0.36][p/8]
        let v=offsets[p%8];return .init(x:size/2+v.0*radius,y:size/2+v.1*radius)
    }
    private func pointName(_ p:Int)->String{
        let rings=["Outer","Middle","Inner"],sites=["top left","top middle","top right","right middle","bottom right","bottom middle","bottom left","left middle"]
        return "\(rings[p/8]) ring, \(sites[p%8])"
    }
    private func board(_ state:MillPracticeState)->some View{
        GeometryReader{geo in
            let size=min(geo.size.width,geo.size.height)
            ZStack{
                RoundedRectangle(cornerRadius:18).fill(Color(red:0.82,green:0.72,blue:0.55).gradient)
                Path{path in
                    for line in MillPlacementGenerator.lines{
                        guard line.count==3 else{continue}
                        let points=line.map{location($0,size:size)}.sorted{a,b in a.x==b.x ? a.y<b.y:a.x<b.x}
                        guard let start=points.first,let end=points.last else{continue}
                        path.move(to:start);path.addLine(to:end)
                    }
                }.stroke(Color(red:0.44,green:0.34,blue:0.21),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round)).accessibilityHidden(true)
                if let winning=state.session.completedLine{
                    Path{path in
                        let sorted=winning.sorted{a,b in
                            let x=location(a,size:size),y=location(b,size:size)
                            return x.x==y.x ? x.y<y.y:x.x<y.x
                        }
                        if let start=sorted.first,let end=sorted.last{
                            path.move(to:location(start,size:size));path.addLine(to:location(end,size:size))
                        }
                    }.stroke(Color.yellow,style:StrokeStyle(lineWidth:5,lineCap:.round)).accessibilityHidden(true)
                }
                ForEach(0..<24,id:\.self){p in
                    let yours=state.session.player.contains(p),theirs=state.session.defender.contains(p)
                    let legal=state.session.legal.contains(p) && !loading
                    Button{place(p)}label:{
                        ZStack{
                            Circle().fill(yours ? green:theirs ? clay:Color(red:0.90,green:0.82,blue:0.66))
                            Circle().strokeBorder(yours || theirs ? Color(red:0.98,green:0.87,blue:0.67):Color(red:0.52,green:0.40,blue:0.23),lineWidth:1.5)
                            if yours{Circle().strokeBorder(Color.white.opacity(0.85),lineWidth:1.5).padding(5)}
                            if theirs{Image(systemName:"diamond").font(.caption.bold()).foregroundStyle(Color.white.opacity(0.85))}
                        }.frame(width:yours || theirs ? 26:15,height:yours || theirs ? 26:15)
                        .frame(width:min(44,max(20,(size-44)*0.15)),height:min(44,max(20,(size-44)*0.15)))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).position(location(p,size:size))
                        .disabled(!legal).accessibilityLabel(pointName(p)+", "+(yours ? "your stone":theirs ? "opponent stone":"empty"))
                }
            }.frame(width:size,height:size)
        }.aspectRatio(1,contentMode:.fit)
    }
    private var ruleButton:some View{Button("Rules"){rules=true}.frame(minHeight:44)}
    private func undoButton(_ s:MillPracticeState)->some View{
        Button("Undo"){guard var next=game,next.undo() else{return};game=next;save()}
            .frame(minHeight:44).disabled(!s.canUndo || loading)
    }
    private func newButton(_ s:MillPracticeState)->some View{
        Button(s.session.status == .won ? "Play another":"New puzzle"){request(s.session.puzzle.difficulty)}
            .frame(minHeight:44).disabled(loading)
    }
    private func place(_ point:Int){
        guard !loading,var next=game,next.play(point:point) != nil else{return}
        if reduceMotion{game=next}else{withAnimation(.easeInOut(duration:0.22)){game=next}}
        save()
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
