import XCTest
import Foundation
import PuzzleMechanics
@testable import PanchaPlay

final class PortableCataloguePracticeTests: XCTestCase {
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
}
