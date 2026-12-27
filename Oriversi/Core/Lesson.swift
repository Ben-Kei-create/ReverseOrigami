struct Lesson {
  let chapter: Int
  let key: String
  let expected: Move?
  var black: [Int] = []
  var white: [Int] = []
  var game: Game {
    if chapter == 12 { return Game(.endless, seed: 42) }
    var g = Game()
    if !black.isEmpty || !white.isEmpty {
      g.cells = Array(repeating: 0, count: 64)
      for i in black { g.cells[i] = 1 }
      for i in white { g.cells[i] = 2 }
      g.history = [g.key: 1]
    }
    return g
  }
  static let steps: [Lesson] = [
    Lesson(chapter: 1, key: "lesson.00", expected: .place(19)),
    Lesson(chapter: 2, key: "lesson.01", expected: .place(26)),
    Lesson(chapter: 3, key: "lesson.02", expected: .place(0)),
    Lesson(chapter: 3, key: "lesson.03", expected: .place(19)),
    Lesson(
      chapter: 4, key: "lesson.04", expected: .fold(10),
      black: [11, 51, 37], white: [17, 41, 29]),
    Lesson(
      chapter: 5, key: "lesson.05", expected: .fold(10),
      black: [11, 51, 37], white: [17, 41, 29]),
    Lesson(chapter: 6, key: "lesson.06", expected: .fold(10), black: [11, 51]),
    Lesson(chapter: 7, key: "lesson.07", expected: .fold(3), white: [17, 22]),
    Lesson(chapter: 7, key: "lesson.08", expected: .fold(10), white: [9, 49]),
    Lesson(
      chapter: 8, key: "lesson.09", expected: .fold(20), black: [33, 12], white: [27]),
    Lesson(
      chapter: 9, key: "lesson.10", expected: .fold(29), black: [17], white: [0, 27]),
    Lesson(chapter: 10, key: "lesson.11", expected: .fold(10), white: [9, 49]),
    Lesson(
      chapter: 10, key: "lesson.12", expected: .fold(10), black: [49], white: [9]),
    Lesson(
      chapter: 11, key: "lesson.13", expected: .fold(10), black: [19, 43, 20], white: [21]),
    Lesson(chapter: 11, key: "lesson.14", expected: .place(19)),
    Lesson(chapter: 12, key: "lesson.15", expected: nil),
    Lesson(chapter: 13, key: "lesson.16", expected: nil),
  ]
}
