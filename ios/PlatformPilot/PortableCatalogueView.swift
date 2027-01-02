import SwiftUI
import PuzzleMechanics

/// The portable native game is a shared presentation across all four Apple
/// pilot platforms. The phone keeps its established richer practice screens;
/// both call the exact same neutral engine.
struct PortableCatalogueHome: View {
    let legacy: () -> Void
    @State private var chosen: PracticeFamily?
    var body: some View {
        Group {
            if let chosen {
                #if os(tvOS)
                PortableCatalogueGame(family:chosen,back:{self.chosen=nil}).id(chosen)
                    .onExitCommand { self.chosen=nil }
                #else
                PortableCatalogueGame(family:chosen,back:{self.chosen=nil}).id(chosen)
                #endif
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        Image("BrandWordmarkRoman").resizable().scaledToFit()
                            .frame(maxWidth:brandWidth).accessibilityLabel("PanchaTarka")
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:tileWidth),spacing:12)],spacing:12) {
                            ForEach(PracticeFamily.available) { family in
                                Button { chosen=family } label: {
                                    VStack(spacing:5) {
                                        Image(systemName:family.symbol)
                                            .font(.title2).foregroundStyle(.orange)
                                            .accessibilityHidden(true)
                                        #if !os(watchOS)
                                        Text(family.name).font(.headline)
                                        Text(family.regionalName).font(.caption)
                                        #endif
                                    }
                                    .frame(maxWidth:.infinity,minHeight:tileHeight)
                                    .contentShape(Rectangle())
                                }.buttonStyle(.bordered)
                                    .accessibilityLabel("\(family.name), \(family.regionalName), \(family.description)")
                                    .disabled(family.portableBands.isEmpty)
                            }
                        }
                        Button("Classic square practice", action:legacy).font(.caption)
                        #if !os(watchOS)
                        Text("Local practice · progress stays on this device").font(.footnote).foregroundStyle(.secondary)
                        #endif
                    }
                    .padding()
                    .frame(maxWidth:1050)
                    .frame(maxWidth:.infinity)
                }
            }
        }
        .background(Color("LaunchBackground"))
        .tint(.orange)
    }
    private var tileWidth:CGFloat {
        #if os(watchOS)
        52
        #elseif os(tvOS)
        230
        #else
        160
        #endif
    }
    private var tileHeight:CGFloat {
        #if os(watchOS)
        48
        #else
        100
        #endif
    }
    private var brandWidth:CGFloat {
        #if os(watchOS)
        125
        #else
        260
        #endif
    }
}

/// One asynchronous local session, with an explicit replacement confirmation.
/// No stale task can replace an accepted board after navigation.
@MainActor private struct PortableCatalogueGame:View {
    let family:PracticeFamily
    let back:()->Void
    @State private var practice:PortableCataloguePractice?
    @State private var work:Task<Void,Never>?
    @State private var requestID:UUID?
    @State private var opened=false
    @State private var message:String?
    @State private var savedUnreadable=false
    @State private var replaceBand:Difficulty?
    @State private var confirmReplace=false
    @State private var confirmRestart=false
    @State private var showRules=false
    private var pending:Bool { requestID != nil }

    var body:some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing:12) {
                    HStack {
                        Button("Puzzles",systemImage:"chevron.left",action:back)
                        Spacer()
                        Button("Rules",systemImage:"questionmark.circle"){showRules=true}
                    }.font(.caption)
                    Text(family.name).font(.headline).accessibilityAddTraits(.isHeader)
                    #if !os(watchOS)
                    Text(family.regionalName).font(.subheadline).foregroundStyle(.secondary)
                    #endif
                    if pending { ProgressView("Preparing board…").font(.caption) }
                    if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
                    if let practice {
                        HStack {
                            Text(practice.band.rawValue.capitalized).font(.caption)
                            Spacer()
                            Button("Undo",systemImage:"arrow.uturn.backward"){apply{ $0.undo() }}
                                .disabled(pending || !practice.canUndo)
                            Button("Restart",systemImage:"arrow.counterclockwise"){confirmRestart=true}
                                .disabled(pending || !practice.hasProgress)
                        }.font(.caption)
                        PortableBoardView(game:practice,viewport:geometry.size.width,disabled:pending,
                              enter:{i,v in apply{$0.enter(v,at:i)}},
                              cycle:{i in apply{$0.cycleLink(i)}},
                              move:{a,b in apply{$0.move(from:a,to:b)}},
                              step:{i in apply{$0.step(i)}})
                            .id(practice.seed+practice.band.rawValue)
                        if practice.board.solved { Label("Solved!",systemImage:"checkmark.seal.fill").foregroundStyle(.green) }
                        if practice.board.failed { Text("Try a different move or restart.").foregroundStyle(.secondary) }
                    }
                    Text(practice == nil ? "Choose difficulty" : "New puzzle").font(.caption.bold())
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:76))],spacing:6) {
                        ForEach(family.portableBands,id:\.rawValue) { band in
                            Button(band.rawValue.capitalized){request(band)}
                                .buttonStyle(.bordered).disabled(pending)
                        }
                    }
                }
                .padding()
                .frame(maxWidth:900)
                .frame(maxWidth:.infinity)
            }
        }
        .task {
            guard !opened else {return}; opened=true
            if let data=UserDefaults.standard.data(forKey:PortableCataloguePractice.saveKey(family)) {
                let target=family
                run({
                    guard data.count<=32_768,let record=try? JSONDecoder().decode(PortableCatalogueRecord.self,from:data),
                          record.family==target else {return nil}
                    return PortableCataloguePractice.restore(record)
                }, restoring:true)
            }
        }
        .onDisappear {
            if pending && practice==nil {opened=false}
            work?.cancel();work=nil;requestID=nil
        }
        .sheet(isPresented:$showRules) {
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    Text(family.name).font(.headline)
                    Text(family.description)
                    Text(rules)
                    Button("Done"){showRules=false}.buttonStyle(.borderedProminent)
                }.padding()
                    .onAppear {UserDefaults.standard.set(true,forKey:PortableCataloguePractice.saveKey(family)+".rules-seen")}
            }
        }
        .alert("Replace saved puzzle?",isPresented:$confirmReplace) {
            Button("Start new",role:.destructive){if let next=replaceBand {begin(next)}}
            Button("Keep playing",role:.cancel){}
        } message:{Text("The existing puzzle stays saved until its replacement is ready.")}
        .alert("Restart this puzzle?",isPresented:$confirmRestart) {
            Button("Restart",role:.destructive){apply{$0.restart()}}
            Button("Keep playing",role:.cancel){}
        } message:{Text("Clear the board and undo history but keep its accepted seed.")}
    }

    private func request(_ band:Difficulty) {
        guard !pending else{return}
        if savedUnreadable || practice?.hasProgress==true {replaceBand=band;confirmReplace=true}
        else {begin(band)}
    }
    private func begin(_ band:Difficulty) {
        let family=family, root=UInt64.random(in:1...UInt64.max)
        run {PortableCataloguePractice.generate(family,band:band,root:root)}
    }
    private func apply(_ change:@escaping @Sendable (inout PortableCataloguePractice)->Bool) {
        guard let previous=practice,!pending else{return}
        run {
            var next=previous
            return change(&next) ? next : nil
        }
    }

    private func run(_ operation:@escaping @Sendable ()->PortableCataloguePractice?,restoring:Bool=false) {
        guard !pending else{return}
        let id=UUID();requestID=id;message=nil
        work=Task { @MainActor in
            let detached=Task.detached(priority:.userInitiated,operation:operation)
            let next=await withTaskCancellationHandler(operation:{await detached.value},onCancel:{detached.cancel()})
            guard !Task.isCancelled,requestID==id else{return}
            requestID=nil;work=nil
            guard let next,let data=try? JSONEncoder().encode(next.record),data.count<=32_768 else {
                savedUnreadable=restoring || savedUnreadable
                message=restoring ? "Saved puzzle could not open. It has not been replaced." : "That board or move was unavailable. Your saved puzzle is unchanged."
                return
            }
            UserDefaults.standard.set(data,forKey:next.saveKey)
            practice=next;savedUnreadable=false
            if !UserDefaults.standard.bool(forKey:next.saveKey+".rules-seen"){showRules=true}
        }
    }

    private var rules:String {
        switch family {
        case .magic: "Fill the empty squares so every row, column and main diagonal has the same total. Use each number once."
        case .pandiagonal: "Every row, column and cyclic diagonal totals 34. Use every number from 1 to 16 once."
        case .knight: "Connect consecutive numbers by chess knight moves. Given numbers stay fixed."
        case .meru: "Each stone above the bottom row equals the sum of its two neighbors below."
        case .loop: "Join all the dots into one connected pattern without a cycle. Each numbered dot counts its joins. Cycle the gaps to joined, separated or undecided."
        case .hunt: "Select a tiger and move along the lines or jump a goat to capture. The defender replies automatically; meet the goal within the available turns."
        case .relay: "Sow seeds from a legal pit. Reach the indicated collection target within the available turns."
        case .mill: "Place a stone at a free point to complete a new line of three. The defender replies after an unsuccessful turn."
        case .pretwa,.dashGuti,.terhuchu: "Select your stone and a destination. Jump over opposing stones to capture them; continue the linked captures when required."
        case .baghBandi: "Move the goats to trap the tigers. The tigers reply; complete the trap before the turn limit."
        case .vaiLungThlan: "Choose a legal pit and sow its seeds. Collect the target within the shown turn limit."
        case .chakravyuha: "Follow the open passages through the rings to the centre. Select the next connected cell."
        }
    }
}

private struct PortableBoardView:View {
    let game:PortableCataloguePractice
    let viewport:CGFloat
    let disabled:Bool
    let enter:(Int,Int?)->Void
    let cycle:(Int)->Void
    let move:(Int,Int)->Void
    let step:(Int)->Void
    private var graphSide:CGFloat { max(480,min(680,viewport-32)) }

    var body:some View {
        switch game.board {
        case .numeric(let x):
            numbers(rows:(0..<x.size).map{row in Array(row*x.size..<(row+1)*x.size)},conflicts:x.conflicts,
                    goal:x.target.map{"Sum = \($0)"} ?? "Consecutive knight moves")
        case .square(let x):
            numbers(rows:(0..<x.size).map{row in Array(row*x.size..<(row+1)*x.size)},conflicts:x.conflicts,goal:"Every line = \(x.target)")
        case .pyramid(let x):
            numbers(rows:(0..<x.rows).map{row in Array(row*(row+1)/2..<(row+1)*(row+2)/2)},conflicts:x.conflicts,
                    goal:"Each stone is the sum of the two below")
        case .loop(let x):
            if case .links(let links)=game.input { PortableLoopBoard(board:x,links:links,disabled:disabled,cycle:cycle) }
        case .hunt(let x):
            let points=PortableGeometry.hunt(graphSide)
            graph(points:points,edges:x.topology.map{[$0.from,$0.to]},player:x.hunters,defender:x.herd,
                  playerIcon:"pawprint.fill",defenderIcon:"leaf.fill",turns:x.remainingTurns)
        case .leap(let x):
            graph(points:PortableGraphPresentation.scaled(x.points,scale:x.coordinateScale,side:graphSide),
                  edges:x.segments,player:x.player,defender:x.defender,playerIcon:"circle.fill",
                  defenderIcon:"circle.inset.filled",turns:x.remainingTurns,
                  ringFrames:PortableGraphPresentation.ringFrames(x.rings,scale:x.coordinateScale,side:graphSide))
        case .tiger(let x):
            graph(points:PortableGraphPresentation.scaled(x.points,scale:x.coordinateScale,side:graphSide),
                  edges:x.segments,player:Array(PortableGraphPresentation.occupiedGoats(x.goats).keys),defender:x.tigers,
                  playerIcon:"leaf.fill",defenderIcon:"pawprint.fill",turns:x.remainingTurns,
                  playerCounts:PortableGraphPresentation.occupiedGoats(x.goats))
        case .mill(let x):
            PortableGraphBoard(points:PortableGeometry.mill(graphSide),edges:x.lines.flatMap{line in zip(line,line.dropFirst()).map{[$0,$1]}},
                player:Set(x.player),defender:Set(x.defender),playerIcon:"circle.fill",defenderIcon:"circle.inset.filled",
                moves:[],placements:Set(x.legal),disabled:disabled || game.board.solved || game.board.failed,move:move,place:step)
                .frame(maxWidth:.infinity)
            Text("\(x.remainingTurns) turns left").font(.caption)
        case .relay(let x):
            PortableSeedBoard(values:x.pits,goal:"Collected \(x.collected) of \(x.target) · \(x.remainingTurns) turns",
                              legal:Set(x.legalPits),disabled:disabled,step:step)
            if !x.held.isEmpty { Text("Held seeds: \(x.held.map(String.init).joined(separator:", "))").font(.caption) }
        case .seed(let x):
            PortableSeedBoard(values:x.seeds,goal:"Collected \(x.taken) of \(x.target) · \(x.remainingTurns) turns",
                              legal:Set(x.legalPits),disabled:disabled,step:step)
        case .maze(let x):
            PortableRingBoard(board:x,disabled:disabled,step:step)
        }
    }

    @ViewBuilder private func numbers(rows:[[Int]],conflicts:[Int],goal:String)->some View {
        if case .entries(let entries)=game.input, let geometry=game.board.entriesGeometry {
            PortableNumberBoard(rows:rows,entries:entries,givens:geometry.givens,symbols:geometry.symbols,
                                conflicts:Set(conflicts),goal:goal,disabled:disabled || game.board.solved,enter:enter)
        }
    }
    private func graph(points:[CGPoint],edges:[[Int]],player:[Int],defender:[Int],playerIcon:String,defenderIcon:String,turns:Int,playerCounts:[Int:Int]=[:],ringFrames:[CGRect]=[])->some View {
        VStack(spacing:8) {
            PortableGraphBoard(points:points,edges:edges,player:Set(player),defender:Set(defender),
                playerIcon:playerIcon,defenderIcon:defenderIcon,playerCounts:playerCounts,ringFrames:ringFrames,moves:game.board.legalMoves,placements:[],
                disabled:disabled || game.board.solved || game.board.failed,move:move,place:step)
            Text("\(turns) turns left").font(.caption)
        }
    }
}

private struct PortableNumberBoard:View {
    let rows:[[Int]]
    let entries:[Int?]
    let givens:[Int?]
    let symbols:[Int]
    let conflicts:Set<Int>
    let goal:String
    let disabled:Bool
    let enter:(Int,Int?)->Void
    @State private var selected:Int?
    @State private var choice:Double=0
    private var cell:CGFloat {
        #if os(tvOS)
        76
        #else
        48
        #endif
    }
    private var ready:Bool { !disabled && selected.map { i in entries.indices.contains(i) && givens[i]==nil } == true }
    private var value:Int { symbols[min(max(0,Int(choice)),symbols.count-1)] }

    var body:some View {
        VStack(spacing:8) {
            Text(goal).font(.caption.bold()).multilineTextAlignment(.center)
            ViewThatFits(in:.horizontal) {
                grid.fixedSize(horizontal:true,vertical:false)
                ScrollView(.horizontal){grid.fixedSize(horizontal:true,vertical:false)}
            }
            if !symbols.isEmpty {
                HStack {
                    Button {choice=max(0,choice-1)} label:{Image(systemName:"minus.circle")}
                        .accessibilityLabel("Previous number").disabled(!ready || choice<=0)
                    #if os(watchOS)
                    Text(String(value)).font(.title3.monospacedDigit())
                        .focusable()
                        .digitalCrownRotation($choice,from:0,through:Double(max(1,symbols.count-1)),by:1,
                                              sensitivity:.medium,isContinuous:false,isHapticFeedbackEnabled:true)
                        .accessibilityLabel("Selected number \(value)")
                    #else
                    Menu("Number \(value)") {
                        ForEach(symbols,id:\.self){number in Button(String(number)){if let i=symbols.firstIndex(of:number){choice=Double(i)}}}
                    }.disabled(!ready)
                    #endif
                    Button {choice=min(Double(symbols.count-1),choice+1)} label:{Image(systemName:"plus.circle")}
                        .accessibilityLabel("Next number").disabled(!ready || choice>=Double(symbols.count-1))
                }.buttonStyle(.bordered)
                HStack {
                    Button("Enter \(value)"){if let selected{enter(selected,value)}}.buttonStyle(.borderedProminent)
                    Button("Clear"){if let selected{enter(selected,nil)}}.buttonStyle(.bordered)
                }.disabled(!ready)
            }
        }
        .accessibilityElement(children:.contain)
        .accessibilityLabel("Number board")
    }

    private var grid:some View {
        VStack(spacing:3) {
            ForEach(rows,id:\.self) { row in
                HStack(spacing:3) {
                    ForEach(row,id:\.self) { i in
                        let given=givens[i] != nil
                        let wrong=conflicts.contains(i)
                        Button {
                            selected=i
                            if let v=entries[i],let j=symbols.firstIndex(of:v){choice=Double(j)}
                        } label:{
                            PortableTile(text:entries[i].map(String.init) ?? "·",
                                         selected:selected==i,locked:given,wrong:wrong,size:cell)
                        }.buttonStyle(.plain)
                            .disabled(disabled || given)
                            .accessibilityLabel("Cell \(i+1), \(entries[i].map(String.init) ?? "empty")\(given ? ", given" : "")\(wrong ? ", conflict" : "")")
                            .accessibilityAddTraits(selected==i ? .isSelected : [])
                    }
                }
            }
        }.padding(4)
    }
}

private struct PortableTile:View {
    let text:String
    let selected:Bool
    let locked:Bool
    let wrong:Bool
    let size:CGFloat
    @Environment(\.isFocused) private var focused
    var body:some View {
        Text(text).font(.body.monospacedDigit().weight(locked ? .bold : .regular))
            .minimumScaleFactor(0.5).lineLimit(1)
            .frame(width:size,height:size)
            .background(locked ? Color.orange.opacity(0.18) : Color.secondary.opacity(0.12),in:RoundedRectangle(cornerRadius:7))
            .overlay {
                RoundedRectangle(cornerRadius:7).strokeBorder(wrong ? Color.red : selected || focused ? Color.orange : Color.secondary.opacity(0.25),lineWidth:wrong || selected || focused ? 3:1)
            }.contentShape(Rectangle())
    }
}

private enum PortableGeometry {
    // Same triangular board positions as the phone; this is presentation
    // geometry only, not a second hunt rule or adjacency implementation.
    static func hunt(_ side:CGFloat)->[CGPoint] {
        let left:CGFloat=28,right=side-28,top:CGFloat=28,bottom=side-28,mid=(left+right)/2
        var output=[CGPoint(x:mid,y:top)]
        for (fraction,outer) in [(0.57,true),(0.72,true),(0.86,true),(1.0,false)] {
            let f=CGFloat(fraction),y=top+(bottom-top)*f
            let ray:[CGFloat]=[0.08,0.36,0.64,0.92].map{mid+(left+(right-left)*$0-mid)*f}
            output += (outer ? [left]+ray+[right] : ray).map{CGPoint(x:$0,y:y)}
        }
        return output
    }
    static func mill(_ side:CGFloat)->[CGPoint] {
        let offsets:[(CGFloat,CGFloat)]=[(-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0)]
        let scales:[CGFloat]=[1,0.68,0.36], center=side/2
        return (0..<24).map { p in
            let radius=(side-56)/2*scales[p/8],o=offsets[p%8]
            return CGPoint(x:center+o.0*radius,y:center+o.1*radius)
        }
    }
    static func ring(_ board:PracticeWireV2.Maze,side:CGFloat)->[CGPoint] {
        let center=side/2, outer=center-28, inner:CGFloat=24
        return (0...board.centre).map { i in
            if i==board.centre {return CGPoint(x:center,y:center)}
            let radius=outer-(outer-inner)*(CGFloat(i/board.sectors)+0.5)/CGFloat(board.rings)
            let a=2*Double.pi*(Double(i%board.sectors)+0.5)/Double(board.sectors)-Double.pi/2
            return CGPoint(x:center+radius*CGFloat(cos(a)),y:center+radius*CGFloat(sin(a)))
        }
    }
}

private struct PortableGraphBoard:View {
    let points:[CGPoint]
    let edges:[[Int]]
    let player:Set<Int>
    let defender:Set<Int>
    let playerIcon:String
    let defenderIcon:String
    var playerCounts:[Int:Int]=[:]
    var ringFrames:[CGRect]=[]
    let moves:[PracticeWireV2.Move]
    let placements:Set<Int>
    let disabled:Bool
    let move:(Int,Int)->Void
    let place:(Int)->Void
    @State private var source:Int?
    private var side:CGFloat {max(points.map(\.x).max() ?? 0,points.map(\.y).max() ?? 0,ringFrames.map(\.maxX).max() ?? 0,ringFrames.map(\.maxY).max() ?? 0)+30}
    private var eligibleSources:Set<Int> {Set(moves.map(\.from))}
    private func available(_ i:Int)->Bool {
        placements.contains(i) || eligibleSources.contains(i) || source.map { a in moves.contains{ $0.from==a && $0.to==i } } == true
    }

    var body:some View {
        VStack(spacing:8) {
            ScrollView(.horizontal) {
                ZStack(alignment:.topLeading) {
                    RoundedRectangle(cornerRadius:12).fill(Color.orange.opacity(0.08))
                    Canvas { context,_ in
                        for ring in ringFrames {
                            context.stroke(Path(ellipseIn:ring),with:.color(.secondary),lineWidth:2)
                        }
                        for edge in edges where edge.count==2 && points.indices.contains(edge[0]) && points.indices.contains(edge[1]) {
                            var path=Path();path.move(to:points[edge[0]]);path.addLine(to:points[edge[1]])
                            context.stroke(path,with:.color(.secondary),lineWidth:2)
                        }
                    }.accessibilityHidden(true)
                    ForEach(points.indices,id:\.self){i in
                        Button {tap(i)} label:{
                            PortableGraphNode(icon:player.contains(i) ? playerIcon : defender.contains(i) ? defenderIcon : nil,
                                number:i+1,count:playerCounts[i],chosen:source==i,available:available(i),opposing:defender.contains(i))
                        }.buttonStyle(.plain).position(points[i])
                            .accessibilityLabel("\(playerCounts[i].map { "\($0) goats" } ?? (player.contains(i) ? "Your piece" : defender.contains(i) ? "Opponent piece" : "Empty")), point \(i+1)")
                            .accessibilityAddTraits(source==i ? .isSelected : [])
                            .disabled(disabled || !available(i))
                    }
                }.frame(width:side,height:side)
            }
            // Visible alternate control for constrained viewport, focus or
            // VoiceOver, not a hidden or test-only action.
            if !moves.isEmpty {
                Menu("Choose move") {
                    ForEach(moves,id:\.portableMoveID) { action in
                        Button("Point \(action.from+1) to \(action.to+1)") {source=nil;move(action.from,action.to)}
                    }
                }.disabled(disabled)
            } else if !placements.isEmpty {
                Menu("Choose intersection"){
                    ForEach(placements.sorted(),id:\.self){p in Button("Point \(p+1)"){place(p)}}
                }.disabled(disabled)
            }
        }.onChange(of:moves){_,_ in source=nil}
    }
    private func tap(_ i:Int){
        if placements.contains(i){source=nil;place(i)}
        else if let a=source,moves.contains(.init(from:a,to:i)){source=nil;move(a,i)}
        else if eligibleSources.contains(i){source=i}
    }
}

private struct PortableGraphNode:View {
    let icon:String?
    let number:Int
    var count:Int?=nil
    let chosen:Bool
    let available:Bool
    let opposing:Bool
    @Environment(\.isFocused) private var focused
    var body:some View {
        VStack(spacing:0) {
            if let icon {
                HStack(spacing:1) {
                    Image(systemName:icon).font(.body).foregroundStyle(opposing ? Color.blue:Color.orange)
                    if let count { Text(String(count)).font(.caption2.bold()) }
                }
            }
            else {Circle().fill(available ? Color.orange.opacity(0.75):Color.secondary.opacity(0.55)).frame(width:8,height:8)}
            Text(String(number)).font(.caption2.monospacedDigit())
        }.frame(width:44,height:44)
            .background(.thinMaterial,in:Circle())
            .overlay{Circle().strokeBorder(chosen || focused ? Color.orange:available ? Color.orange.opacity(0.55):Color.clear,lineWidth:chosen || focused ? 3:1)}
            .contentShape(Circle())
    }
}

private struct PortableLoopBoard:View {
    let board:PracticeWire.Loop
    let links:[Bool?]
    let disabled:Bool
    let cycle:(Int)->Void
    private let side:CGFloat=270
    private var dots:[CGPoint] {
        (0..<(board.size*board.size)).map{i in
            let step=(side-44)/CGFloat(max(1,board.size-1))
            return CGPoint(x:22+CGFloat(i%board.size)*step,y:22+CGFloat(i/board.size)*step)
        }
    }
    var body:some View {
        ScrollView(.horizontal) {
            let points=dots
            ZStack(alignment:.topLeading) {
                Canvas{context,_ in
                    for (i,e) in board.edges.enumerated(){
                        var line=Path();line.move(to:points[e.from]);line.addLine(to:points[e.to])
                        context.stroke(line,with:.color(links[i]==true ? .orange:.secondary),
                                       style:StrokeStyle(lineWidth:links[i]==true ? 4:2,dash:links[i]==nil ? [4,5]:[]))
                    }
                    if board.solved,let boundary=board.boundary,let first=boundary.first {
                        let unit=(side-44)/CGFloat(max(1,board.size-1))/3
                        func point(_ v:PracticeWire.Point)->CGPoint {
                            CGPoint(x:22+(CGFloat(v.x)-1.5)*unit,y:22+(CGFloat(v.y)-1.5)*unit)
                        }
                        var path=Path();path.move(to:point(first))
                        for vertex in boundary.dropFirst(){path.addLine(to:point(vertex))}
                        path.closeSubpath()
                        context.stroke(path,with:.color(.orange),style:StrokeStyle(lineWidth:4,lineCap:.round,lineJoin:.round))
                    }
                }.accessibilityHidden(true)
                ForEach(board.edges.indices,id:\.self){i in
                    let e=board.edges[i],a=points[e.from],b=points[e.to]
                    Button {cycle(i)} label:{
                        PortableTile(text:links[i]==true ? "✓":links[i]==false ? "×":"?",selected:links[i]==true,
                                     locked:board.fixed[i] != nil,wrong:false,size:44)
                    }.buttonStyle(.plain).position(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
                        .disabled(disabled || board.solved || board.fixed[i] != nil)
                        .accessibilityLabel("Gap \(e.from+1) to \(e.to+1), \(links[i]==true ? "joined":links[i]==false ? "separated":"undecided")")
                }
                ForEach(points.indices,id:\.self){i in
                    ZStack{Circle().fill(Color.orange.opacity(0.22))
                        Text(board.clues[i].map(String.init) ?? "·").font(.headline)}
                    .frame(width:32,height:32).position(points[i])
                    .accessibilityLabel("Dot \(i+1), \(board.clues[i].map(String.init) ?? "no clue")")
                }
            }.frame(width:side,height:side)
        }
    }
}

private struct PortableSeedBoard:View {
    let values:[Int]
    let goal:String
    let legal:Set<Int>
    let disabled:Bool
    let step:(Int)->Void
    var body:some View {
        VStack(spacing:10) {
            Text(goal).font(.caption).multilineTextAlignment(.center)
            LazyVGrid(columns:[GridItem(.adaptive(minimum:48))],spacing:6) {
                ForEach(values.indices,id:\.self){i in
                    Button {step(i)} label:{
                        VStack(spacing:3){
                            Image(systemName:"leaf.fill").foregroundStyle(.orange)
                            Text(String(values[i])).font(.headline.monospacedDigit())
                            Text("Pit \(i+1)").font(.caption2)
                        }.frame(minHeight:48).frame(maxWidth:.infinity)
                    }.buttonStyle(.bordered).disabled(disabled || !legal.contains(i))
                        .accessibilityLabel("Pit \(i+1), \(values[i]) seeds")
                }
            }
        }
    }
}

private struct PortableRingBoard:View {
    let board:PracticeWireV2.Maze
    let disabled:Bool
    let step:(Int)->Void
    private let side:CGFloat=480
    private func name(_ i:Int)->String {
        i==board.centre ? "Centre" : "Ring \(i/board.sectors+1), position \(i%board.sectors+1)"
    }
    var body:some View {
        VStack(spacing:8) {
            ScrollView(.horizontal) {
                let points=PortableGeometry.ring(board,side:side)
                ZStack(alignment:.topLeading) {
                    Canvas{context,_ in
                        for i in board.open.indices {
                            for j in board.open[i] where j>i && points.indices.contains(j) {
                                var p=Path();p.move(to:points[i]);p.addLine(to:points[j])
                                context.stroke(p,with:.color(.secondary),lineWidth:2)
                            }
                        }
                        if let first=board.path.first {
                            var p=Path();p.move(to:points[first]);for i in board.path.dropFirst(){p.addLine(to:points[i])}
                            context.stroke(p,with:.color(.orange),style:StrokeStyle(lineWidth:5,lineCap:.round))
                        }
                        for i in points.indices {
                            let rect=CGRect(x:points[i].x-3,y:points[i].y-3,width:6,height:6)
                            context.fill(Path(ellipseIn:rect),with:.color(i==board.centre ? .green:.secondary))
                        }
                    }.accessibilityHidden(true)
                    if let current=board.path.last {
                        Circle().fill(Color.orange).frame(width:12,height:12).position(points[current])
                            .accessibilityLabel("Current position, \(name(current))")
                    }
                    ForEach(board.legal,id:\.self){i in
                        Button {step(i)} label:{PortableGraphNode(icon:nil,number:i+1,chosen:false,available:true,opposing:false)}
                            .buttonStyle(.plain).position(points[i]).disabled(disabled || board.solved)
                            .accessibilityLabel("Move to \(name(i))")
                    }
                }.frame(width:side,height:side)
            }
            if !board.solved {
                Menu("Choose step"){ForEach(board.legal,id:\.self){i in Button(name(i)){step(i)}}}
                    .disabled(disabled)
            }
        }
    }
}

private extension PracticeWireV2.Move {
    var portableMoveID: String { "\(from):\(to)" }
}
