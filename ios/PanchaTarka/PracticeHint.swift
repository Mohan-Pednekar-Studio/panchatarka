import PuzzleMechanics

/// A hint is one correct ordinary move, so it saves, replays and undoes like
/// any other. Nil means no move from this position can solve the puzzle.
enum PracticeHint {
    /// The cell to fill in a number puzzle: the selected one if it is not yet
    /// right, else the first empty one, else the first wrong one.
    static func cell(entries: [Int?], solution: [Int], selected: Int?,
                     editable: (Int) -> Bool) -> (index: Int, value: Int)? {
        let open = entries.indices.filter { editable($0) && entries[$0] != solution[$0] }
        let chosen = selected.flatMap { open.contains($0) ? $0 : nil }
        guard let index = chosen ?? open.first(where: { entries[$0] == nil }) ?? open.first else { return nil }
        return (index, solution[index])
    }
}

extension HuntPracticeState {
    var hint: LocalDailyMove? {
        guard session.status == .playing else { return nil }
        for move in session.legalMoves {
            guard let from = move.from else { continue }
            var next = self
            guard next.play(from: from, to: move.to) != nil else { continue }
            if next.session.status == .won || next.hint != nil { return .hunt(from: from, to: move.to) }
        }
        return nil
    }
}

extension RelayPracticeState {
    var hint: LocalDailyMove? {
        guard session.status == .playing else { return nil }
        for pit in session.legalPits {
            var next = self
            guard next.play(pit: pit) != nil else { continue }
            if next.session.status == .won || next.hint != nil { return .relay(pit: pit) }
        }
        return nil
    }
}

extension MillPracticeState {
    var hint: LocalDailyMove? {
        guard session.status == .playing else { return nil }
        for point in session.legal {
            var next = self
            guard next.play(point: point) != nil else { continue }
            if next.session.status == .won || next.hint != nil { return .mill(point: point) }
        }
        return nil
    }
}

extension LoopPracticeState {
    /// The board is small enough (12 gaps) to search outright.
    var hint: LocalDailyMove? {
        guard !solved else { return nil }
        let count = puzzle.fixed.count
        for mask in 0..<(1 << count) {
            let answer: [Bool?] = (0..<count).map { mask & (1 << $0) != 0 }
            guard puzzle.isSolved(answer) else { continue }
            let open = links.indices.filter { editable($0) && links[$0] != answer[$0] }
            // Fix a mistake first, then join, then mark a gap separated.
            guard let edge = open.first(where: { links[$0] != nil })
                    ?? open.first(where: { answer[$0] == true }) ?? open.first else { return nil }
            return .loopSet(edge: edge, value: answer[edge])
        }
        return nil
    }
}

extension LocalDailyFamilyState {
    var hint: LocalDailyMove? {
        switch self {
        case .magic(let x):
            PracticeHint.cell(entries: x.entries, solution: x.puzzle.solution, selected: nil, editable: x.editable)
                .map { .squareEnter(index: $0.index, value: $0.value) }
        case .pandiagonal(let x):
            PracticeHint.cell(entries: x.entries, solution: x.puzzle.solution, selected: nil, editable: x.editable)
                .map { .squareEnter(index: $0.index, value: $0.value) }
        case .knight(let x):
            PracticeHint.cell(entries: x.entries, solution: x.puzzle.solution, selected: nil, editable: x.editable)
                .map { .knightEnter(index: $0.index, value: $0.value) }
        case .hunt(let x): x.hint
        case .loop(let x): x.hint
        case .relay(let x): x.hint
        case .mill(let x): x.hint
        }
    }
}
