struct Lesson {
  let chapter: Int
  let text: String
  let english: String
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
    Lesson(chapter: 1, text: "金色の印をタップ", english: "Tap the gold dot", expected: .place(19)),
    Lesson(
      chapter: 2, text: "左から白を挟み、黒に返そう", english: "Capture white from the left",
      expected: .place(26)),
    Lesson(
      chapter: 3, text: "左上の空白をタップしてみよう", english: "Try the top left corner", expected: .place(0)),
    Lesson(chapter: 3, text: "挟める場所なら置けます", english: "Now trap a disc", expected: .place(19)),
    Lesson(
      chapter: 4, text: "左端の金色の点に触れよう", english: "Touch the left gold point", expected: .fold(10),
      black: [11, 51, 37], white: [17, 41, 29]),
    Lesson(
      chapter: 5, text: "同色だけが消えます。横に折ろう", english: "Fold across. Only matching pairs vanish",
      expected: .fold(10), black: [11, 51, 37], white: [17, 41, 29]),
    Lesson(
      chapter: 6, text: "自分の黒も消えます", english: "Your discs vanish too", expected: .fold(10),
      black: [11, 51]),
    Lesson(
      chapter: 7, text: "上下の点を結んで縦折り", english: "Connect top to bottom", expected: .fold(3),
      white: [17, 22]),
    Lesson(
      chapter: 7, text: "左右の点を結んで横折り", english: "Connect left to right", expected: .fold(10),
      white: [9, 49]),
    Lesson(
      chapter: 8, text: "対角線で折ろう。線上の白は残ります", english: "Fold diagonally. White stays",
      expected: .fold(20), black: [33, 12], white: [27]),
    Lesson(
      chapter: 9, text: "隣り合う辺を結んで角折り", english: "Join adjacent edges", expected: .fold(29),
      black: [17], white: [0, 27]),
    Lesson(
      chapter: 10, text: "横線を吸着させ、中央に戻して離そう", english: "Snap across, pull back and release",
      expected: .fold(10), white: [9, 49]),
    Lesson(
      chapter: 10, text: "横に折ってみよう。異色は残ります", english: "Try folding unlike colors",
      expected: .fold(10), black: [49], white: [9]),
    Lesson(
      chapter: 11, text: "横に折って白の置き場を作ろう", english: "Fold to make space for white",
      expected: .fold(10), black: [19, 43, 20], white: [21]),
    Lesson(
      chapter: 11, text: "空いた場所に白を置こう", english: "Play white in the gap", expected: .place(19)),
    Lesson(
      chapter: 12, text: "3回折ろう。毎回3駒補充されます", english: "Fold three times. Three discs refill",
      expected: nil),
    Lesson(
      chapter: 13, text: "自由に置く・折るを試して2手進めよう", english: "Play two moves using taps or folds",
      expected: nil),
  ]
}
