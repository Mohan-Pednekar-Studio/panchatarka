import Foundation
import PuzzleMechanics

let beginner = PandiagonalPracticeGenerator.replay(recipeVersion: 1, difficulty: .beginner, seed: 42)!
let easy = PandiagonalPracticeGenerator.replay(recipeVersion: 1, difficulty: .easy, seed: 42)!
let values = ["beginner": beginner.solution, "easy": easy.solution]
let data = try JSONSerialization.data(withJSONObject: values, options: [.sortedKeys])
print(String(decoding: data, as: UTF8.self))
