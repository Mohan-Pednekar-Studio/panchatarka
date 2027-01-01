import Foundation

/// Pencil marks for the number puzzles, kept beside the board they belong to.
/// Never part of the puzzle, its proof or its solve check.
struct PanchaNotes: Codable, Equatable, Sendable {
    private(set) var puzzle: String
    private var marks: [Int: Set<Int>] = [:]

    init(puzzle: String) { self.puzzle = puzzle }

    var isEmpty: Bool { marks.isEmpty }

    subscript(_ cell: Int) -> [Int] { (marks[cell] ?? []).sorted() }

    mutating func toggle(_ value: Int, at cell: Int) {
        var cellMarks = marks[cell] ?? []
        if cellMarks.remove(value) == nil { cellMarks.insert(value) }
        marks[cell] = cellMarks.isEmpty ? nil : cellMarks
    }

    /// What VoiceOver reads for a cell's content, pencil marks included.
    static func spoken(_ value: Int?, notes: [Int]) -> String {
        if let value { return String(value) }
        return notes.isEmpty ? "empty" : "empty, notes " + notes.map(String.init).joined(separator: ", ")
    }

    mutating func clear(_ cell: Int) { marks[cell] = nil }

    mutating func clearAll() { marks = [:] }

    /// Marks saved for another board are ignored, not carried over.
    static func load(key: String, puzzle: String, from defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: key),
              let saved = try? JSONDecoder().decode(Self.self, from: data),
              saved.puzzle == puzzle else { return Self(puzzle: puzzle) }
        return saved
    }

    func save(key: String, to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: key) }
    }
}
