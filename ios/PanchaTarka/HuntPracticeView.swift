import SwiftUI
import PuzzleMechanics

/// The tactical adaptation uses only legal shared-engine transitions.
/// No hidden controls, hint currency or competitive submission.
struct HuntPracticeView: View {
    @State private var practice: HuntPracticeState?
    @State private var selected: Int?
    @State private var level: Difficulty = .beginner
    @State private var busy = false
    @State private var loadError = false
    @State private var restoreError = false
    @State private var confirmNew = false
    @State private var showRules = false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        practice.map { "\($0.session.puzzle.difficulty.rawValue)-\($0.session.puzzle.seed)" }
    }
    @State private var initialOpened = false
    @State private var generation = UUID()
    @State private var notice: String?
    @Environment(\.colorScheme) private var scheme

    private var forest: Color { scheme == .dark ? Color(red:0.12,green:0.24,blue:0.20) : Color(red:0.88,green:0.91,blue:0.81) }
    private var ink:Color { scheme == .dark ? .white : Color(red:0.12,green:0.30,blue:0.26) }
    private var lineColor:Color { scheme == .dark ? Color(red:0.76,green:0.64,blue:0.41) : Color(red:0.45,green:0.33,blue:0.14) }

    var body: some View {
        VStack(spacing:12) {
            PanchaPuzzleHeader(family: .hunt, subtitle: "Goat & Tiger · Tactical practice") {
                if let game=practice {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules=true }
                    PanchaRestartTool { restart() }
                        .disabled(busy || !(practice?.hasProgress ?? false) || practice?.session.status == .won)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.session.puzzle.difficulty)
                    }.disabled(busy)
                }
            }
            PanchaDifficultyBar(levels: HuntPracticeGenerator.supportedDifficulties,
                                selected: practice?.session.puzzle.difficulty ?? level,
                                disabled: busy) { propose($0) }
            if busy { ProgressView("Preparing your puzzle…") }
            if loadError {
                Text(restoreError ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle yet.")
                    .font(.subheadline).multilineTextAlignment(.center)
                Button("Try another") { propose(level) }.buttonStyle(.bordered).disabled(busy)
            }
            if let game=practice {
                playArea(game)
            }
        }
        .foregroundStyle(ink)
        .panchaSelectFeedback(selected)
        .panchaSolvedFeedback(practice.map { $0.session.status == .won })
        .task {
            guard !initialOpened else{return}
            initialOpened=true
            await openInitial()
        }
        .onDisappear { generation=UUID() }
        .confirmationDialog("Start a new puzzle?",isPresented:$confirmNew,titleVisibility:.visible) {
            Button("Start new puzzle",role:.destructive) { load(level) }
            Button("Keep playing",role:.cancel) {}
        } message: { Text("Your current practice will be replaced only when a new puzzle is ready.") }
        .toolbar {
            if let practice {
                ToolbarItem(placement: .principal) {
                    PanchaClockBar(clock: $clock)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if PanchaHintTool.isAvailable {
                        PanchaHintTool(next: { self.practice?.hint }, apply: applyHint)
                            .disabled(practice.session.status == .won || busy)
                    }
                }
            }
        }
        .panchaClock($clock, family: .hunt, puzzle: boardID,
                     moves: practice?.inputs, solved: practice?.session.status == .won, restarts: restarts, covered: showRules)
        .panchaFirstRules(.hunt, isPresented: $showRules)
        .sheet(isPresented:$showRules) {
            NavigationStack {
                ScrollView {
                    VStack(alignment:.leading,spacing:14) {
                        Text("Aadu Puli Attam").font(.title.bold())
                        Text("Move one tiger along a line to an empty neighboring point. To capture a goat, jump over it to an empty point on the same straight line. The defender automatically makes a legal goat move after yours.")
                        Text("In this modern tactical practice, start with four goats captured. Capture the fifth within the displayed hunter-turn limit. The defender will refute a poor move when possible.")
                        Text(PracticeFamily.hunt.note)
                    }.padding(20)
                }.navigationTitle("How to play").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){showRules=false}}}
            }.presentationDetents([.medium,.large])
        }
    }

    private func board(_ game:HuntPracticeState)->some View {
        GeometryReader { geo in
            let w=geo.size.width,h=geo.size.height
            let points=Self.points(width:w,height:h)
            ZStack {
                Canvas { context,_ in
                    var p=Path()
                    for e in HuntPracticeGenerator.links {
                        p.move(to:points[e.from]);p.addLine(to:points[e.to])
                    }
                    context.stroke(p,with:.color(lineColor),lineWidth:1.8)
                }.accessibilityHidden(true)
                ForEach(points.indices,id:\.self) { i in
                    let tiger=game.session.board.hunters.contains(i)
                    let goat=game.session.board.herd.contains(i)
                    let role=tiger ? "Tiger":goat ? "Goat":"Empty"
                    let reachable:Bool=selected.map{from in game.session.legalMoves.contains{$0.from==from && $0.to==i}} ?? false
                    let gap=points.indices.filter{$0 != i}.map{hypot(points[$0].x-points[i].x,points[$0].y-points[i].y)}.min() ?? 44
                    let tap=min(44,max(22,gap-2))
                    Button { tapPoint(i,game:game) } label:{
                        ZStack {
                            Circle().fill(tiger ? Color(red:0.84,green:0.64,blue:0.30):goat ? Color(red:0.84,green:0.90,blue:0.78):forest)
                            Circle().strokeBorder(selected==i ? PanchaPalette(scheme).alert:lineColor,lineWidth:selected==i ? 3:1.5)
                            if reachable { Circle().fill(PanchaPalette(scheme).alert.opacity(0.55)).padding(-5) }
                            if tiger || goat { HuntToken(tiger:tiger).foregroundStyle(Color(red:0.12,green:0.24,blue:0.20)).padding(5) }
                        }
                        .frame(width:tiger || goat ? 27:12,height:tiger || goat ? 27:12)
                        .frame(width:tap,height:tap).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(points[i])
                    .accessibilityLabel("\(role), point \(i+1)")
                    .accessibilityAddTraits(selected==i ? [.isSelected]:[])
                    .disabled(busy || game.session.status != .playing)
                }
            }
        }.frame(height:315)
    }
    private static func points(width:CGFloat,height:CGFloat)->[CGPoint] {
        let left:CGFloat=22,right=max(left,width-22),top:CGFloat=22,bottom=max(top,height-22)
        let mid=(left+right)/2
        var output=[CGPoint(x:mid,y:top)]
        for (fraction,outer) in [(0.57,true),(0.72,true),(0.86,true),(1.0,false)] {
            let f=CGFloat(fraction),y=top+(bottom-top)*f
            let ray:[CGFloat]=[0.08,0.36,0.64,0.92].map{mid+(left+(right-left)*$0-mid)*f}
            let xs=outer ? [left]+ray+[right]:ray
            output += xs.map{CGPoint(x:$0,y:y)}
        }
        return output
    }
    private func tapPoint(_ i:Int,game:HuntPracticeState) {
        guard !busy,game.session.status == .playing else{return}
        if game.session.board.hunters.contains(i) { selected=i;notice=nil;return }
        if let selected { perform(from:selected,to:i) }
    }
    private func perform(from:Int,to:Int) {
        guard !busy,var game=practice else{return}
        guard game.play(from:from,to:to) != nil else {notice="That move is not legal.";return}
        practice=game;selected=nil;notice=nil;save()
        PanchaFeel.play(.move)
    }
    private func applyHint(_ move:LocalDailyMove) {
        guard case .hunt(let from, let to)=move else{return}
        perform(from:from,to:to)
    }
    private func restart() {
        guard !busy, practice != nil else { return }
        practice?.restart();restarts += 1
        selected = nil
        notice = nil
        save()
    }
    private func playArea(_ game: HuntPracticeState) -> some View {
        PanchaSplit {
            PanchaStatusCard(title: game.session.status == .won ? "Solved!" : game.session.status == .failed ? "Not this one. Tap Undo." : "Capture one more goat",
                             detail: "\(game.session.remainingHunterTurns) move\(game.session.remainingHunterTurns == 1 ? "" : "s") left")

            board(game).panchaPaused($clock)
        } second: {
            if game.session.status == .won { PanchaSolvedCard(next: { propose(game.session.puzzle.difficulty) }) }
            if game.session.status == .playing {
                Text(notice ?? "Tap a tiger, then an empty point.").font(.subheadline).multilineTextAlignment(.center)
                // Full-size route for smaller screens and VoiceOver.
                // List every legal move for the selected tiger, never the answer.
                PanchaMoveList {
                    Menu {
                        ForEach(game.session.board.hunters,id:\.self) { tiger in
                            Button("Tiger at point \(tiger+1)") { selected=tiger;notice=nil }
                        }
                    } label: { Label("Select tiger",systemImage:"hand.point.up.left").frame(minHeight:44) }
                    .disabled(busy)
                    if let selected {
                        let legal=game.session.legalMoves.filter{$0.from==selected}
                        if !legal.isEmpty {
                            Menu {
                                ForEach(legal.indices,id:\.self) { i in
                                    let move=legal[i]
                                    Button("Move to point \(move.to+1)") { perform(from:selected,to:move.to) }
                                }
                            } label: {
                                Label("Legal destinations",systemImage:"arrow.turn.down.right").frame(minHeight:44)
                            }.disabled(busy)
                        }
                    }
                }
                .disabled(clock.paused)
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { undo() }
                    .disabled(!game.canUndo || busy || clock.paused)
            }
        }
    }

    private func save() {
        guard let practice,let data=try? JSONEncoder().encode(practice.snapshot) else{return}
        UserDefaults.standard.set(data,forKey:HuntPracticeState.saveKey)
    }
    private func undo() {
        guard !busy,var game=practice,game.undo() else{return}
        practice=game;selected=nil;notice=nil;save()
    }
    private func propose(_ next:Difficulty) {
        guard !busy else{return}
        level=next
        if (practice?.hasProgress==true && practice?.session.status != .won) || restoreError {confirmNew=true}
        else{load(next)}
    }
    private func load(_ next:Difficulty) {
        level=next;busy=true;loadError=false;restoreError=false
        let token=UUID();generation=token
        let seed=UInt64.random(in:1...UInt64.max)
        Task { @MainActor in
            let game=await Task.detached(priority:.userInitiated){HuntPracticeState.generate(difficulty:next,seed:seed)}.value
            guard token==generation else{return}
            busy=false
            if let game {practice=game;selected=nil;notice=nil;save()}
            else{loadError=true;restoreError=practice==nil && UserDefaults.standard.data(forKey:HuntPracticeState.saveKey) != nil}
        }
    }
    private func openInitial()async {
        if let data=UserDefaults.standard.data(forKey:HuntPracticeState.saveKey) {
            busy=true;let token=UUID();generation=token
            let game=await Task.detached(priority:.userInitiated){() -> HuntPracticeState? in
                guard let snapshot=try? JSONDecoder().decode(HuntPracticeState.Snapshot.self,from:data) else{return nil}
                return HuntPracticeState.restore(snapshot)
            }.value
            guard token==generation else{return}
            busy=false
            if let game {practice=game;level=game.session.puzzle.difficulty}
            else{loadError=true;restoreError=true}
        }else{load(.beginner)}
    }
}

private struct HuntToken: Shape {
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
