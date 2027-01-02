import XCTest
import Foundation
import PuzzleMechanics
@testable import PanchaPlay

final class PortableCataloguePracticeTests: XCTestCase {
    func testGeneratedPreviewCatalogueMatchesEveryQualifiedNeutralRoute() {
        XCTAssertEqual(Set(PracticeFamily.cataloguePreviewBands.keys), PracticeFamily.internalPreview)
        for family in PracticeFamily.allCases {
            let declared = PracticeFamily.cataloguePublicBands[family] ?? PracticeFamily.cataloguePreviewBands[family]
            XCTAssertEqual(declared, family.portableBands, family.rawValue)
            XCTAssertFalse(family.portableBands.isEmpty, family.rawValue)
        }
    }

    func testAllProductFamiliesAndBandsUseActualNeutralInputOnlyReplay() throws {
        XCTAssertEqual(PracticeFamily.available.count,14)
        XCTAssertEqual(PracticeFamily.available.reduce(0){$0+$1.portableBands.count},41)
        for family in PracticeFamily.available {
            for band in family.portableBands {
                let roots:[UInt64]
                if family == .magic {
                    roots = [band == .medium ? 3233525438824603705 : band == .hard ? 12648430 : band == .expert ? 6674314954967342638 : 12345]
                } else if family == .knight { roots=[42,12648430] }
                else if family == .meru { roots=[7,42] }
                else { roots=Array(stride(from:UInt64(1),through:256,by:16)) }
                var session=try XCTUnwrap(roots.lazy.compactMap{PortableCataloguePractice.generate(family,band:band,root:$0)}.first,"\(family.rawValue)/\(band.rawValue)")
                let initial=session.record
                XCTAssertEqual(PortableCataloguePractice.restore(initial)?.board,session.board)
                switch session.input {
                case .entries(let entries):
                    let geometry=try XCTUnwrap(session.board.entriesGeometry)
                    let cell=try XCTUnwrap(entries.firstIndex(where:{$0==nil}))
                    if let locked=geometry.givens.firstIndex(where:{$0 != nil}) { XCTAssertFalse(session.enter(nil,at:locked)) }
                    XCTAssertTrue(session.enter(try XCTUnwrap(geometry.symbols.first),at:cell))
                case .links(let links):
                    let i=try XCTUnwrap(links.firstIndex(where:{$0==nil}))
                    XCTAssertTrue(session.cycleLink(i))
                case .moves:
                    let move=try XCTUnwrap(session.board.legalMoves.first)
                    XCTAssertFalse(session.move(from:-1,to:-1))
                    XCTAssertTrue(session.move(from:move.from,to:move.to))
                case .steps:
                    let step=try XCTUnwrap(session.board.legalSteps.first)
                    XCTAssertFalse(session.step(-1))
                    XCTAssertTrue(session.step(step))
                }
                let record=session.record, data=try JSONEncoder().encode(record)
                let text=String(decoding:data,as:UTF8.self)
                XCTAssertFalse(text.contains("solution"));XCTAssertFalse(text.contains("reward"))
                let restored=try XCTUnwrap(PortableCataloguePractice.restore(JSONDecoder().decode(PortableCatalogueRecord.self,from:data)))
                XCTAssertEqual(restored.board,session.board)
                XCTAssertEqual(restored.record,record)
                if !session.board.solved { XCTAssertTrue(session.undo()); XCTAssertEqual(session.record,initial) }
                print("PORTABLE \(family.rawValue)/\(band.rawValue) accepted=\(initial.seed)")
            }
        }
    }

    func testActualSignedGraphGeometryAndGoatStacksRemainVisible() throws {
        for family: PracticeFamily in [.pretwa,.dashGuti,.terhuchu,.baghBandi] {
            let band=try XCTUnwrap(family.portableBands.first)
            let game=try XCTUnwrap((1...64).lazy.compactMap{PortableCataloguePractice.generate(family,band:band,root:UInt64($0))}.first)
            let points:[[Int]], scale:Int
            switch game.board {
            case .leap(let x):
                points=x.points;scale=x.coordinateScale
                for side:CGFloat in [480,680] {
                    let frames=PortableGraphPresentation.ringFrames(x.rings,scale:scale,side:side)
                    XCTAssertEqual(frames.count,x.rings.count)
                    if family == .pretwa { XCTAssertEqual(frames.count,3) }
                    for (frame,radius) in zip(frames,x.rings) {
                        XCTAssertEqual(frame.midX,side/2,accuracy:0.001)
                        XCTAssertEqual(frame.midY,side/2,accuracy:0.001)
                        XCTAssertEqual(frame.width/2,CGFloat(radius)*(side/2-30)/CGFloat(scale),accuracy:0.001)
                        XCTAssertTrue(frame.minX>=30 && frame.maxX<=side-30)
                    }
                }
            case .tiger(let x):
                points=x.points;scale=x.coordinateScale
                let goats=PortableGraphPresentation.occupiedGoats(x.goats)
                XCTAssertEqual(goats.values.reduce(0,+),x.goats.reduce(0,+))
                XCTAssertEqual(Set(goats.keys),Set(x.goats.indices.filter{x.goats[$0]>0}))
                for i in goats.keys { XCTAssertEqual(goats[i],x.goats[i]);XCTAssertFalse(x.tigers.contains(i)) }
                // Actual generated boards can have fully dispersed goats.
                // Also exercise the presentation of a public count vector
                // with a pile; this does not generate or mutate a game.
                XCTAssertEqual(PortableGraphPresentation.occupiedGoats([0,5,0,2,1]),[1:5,3:2,4:1])
            default: XCTFail("Unexpected graph");continue
            }
            XCTAssertTrue(points.contains(where:{$0.contains(where:{$0<0})}))
            for side:CGFloat in [480,680] {
                let positions=PortableGraphPresentation.scaled(points,scale:scale,side:side)
                XCTAssertEqual(positions.count,points.count)
                for (raw,point) in zip(points,positions) {
                    XCTAssertTrue((30...side-30).contains(point.x))
                    XCTAssertTrue((30...side-30).contains(point.y))
                    XCTAssertEqual(point.x,side/2 + CGFloat(raw[0])*(side/2-30)/CGFloat(scale),accuracy:0.001)
                    XCTAssertEqual(point.y,side/2 + CGFloat(raw[1])*(side/2-30)/CGFloat(scale),accuracy:0.001)
                }
            }
        }
    }

    func testRingMazeCanBacktrackToEntranceAndReplay() throws {
        let band=try XCTUnwrap(PracticeFamily.chakravyuha.portableBands.first)
        var game=try XCTUnwrap((1...64).lazy.compactMap{PortableCataloguePractice.generate(.chakravyuha,band:band,root:UInt64($0))}.first)
        let initial=game.record
        guard case .maze(let maze)=game.board else{return XCTFail("Missing maze")}
        let first=try XCTUnwrap(maze.legal.first)
        XCTAssertTrue(game.step(first))
        XCTAssertTrue(game.board.legalSteps.contains(maze.entrance))
        XCTAssertTrue(game.step(maze.entrance))
        XCTAssertEqual(game.record,initial)
        XCTAssertEqual(PortableCataloguePractice.restore(game.record)?.board,game.board)
        XCTAssertTrue(game.undo())
        XCTAssertEqual(game.record.input,.steps([first]))
    }
}
