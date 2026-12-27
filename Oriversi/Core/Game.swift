import Foundation

struct Point: Equatable {
  let x, y: Int
  init(_ x: Int, _ y: Int) {
    self.x = x
    self.y = y
  }
}

struct Crease {
  let a, b: Point
  let nx, ny, k: Int
  let sign: Int
  var pairs: [(Int, Int)] = []

  // Positive distances lie on the moving sheet.
  func side(_ x: Int, _ y: Int) -> Int {
    sign * (nx * x + ny * y - k)
  }

  func mirror(_ i: Int) -> Int? {
    let x = i % 8
    let y = i / 8
    let d = (nx * (2 * x + 1) + ny * (2 * y + 1) - 2 * k) / (nx * nx + ny * ny)
    let u = x - nx * d
    let v = y - ny * d
    guard (0..<8).contains(u), (0..<8).contains(v) else { return nil }
    return v * 8 + u
  }

  init(_ nx: Int, _ ny: Int, _ k: Int) {
    self.nx = nx
    self.ny = ny
    self.k = k
    sign = k > 4 * (nx + ny) || (k == 4 * (nx + ny) && ny != -1) ? 1 : -1
    var ends = [Point]()
    for x in 0...8 {
      for y in 0...8 where x == 0 || y == 0 || x == 8 || y == 8 {
        if nx * x + ny * y == k { ends.append(Point(x, y)) }
      }
    }
    a = ends[0]
    b = ends[1]
    for i in 0..<64 {
      if let j = mirror(i), i < j { pairs.append((i, j)) }
    }
  }

  static let all =
    (1...7).map { Crease(1, 0, $0) }
    + (1...7).map { Crease(0, 1, $0) }
    + (-6...6).map { Crease(1, -1, $0) }
    + (2...14).map { Crease(1, 1, $0) }
}

enum Move: Hashable {
  case place(Int)
  case fold(Int)
}
enum Mode: String, Codable, CaseIterable { case endless, duel, easy, normal, hard }
struct Rules: Codable {
  var folds = 0, turns = 0, minutes = 0
  var repetition = true
}

struct SplitMix: RandomNumberGenerator, Codable {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

struct Game: Codable {
  var version = 1
  var id = UUID()
  var cells = Array(repeating: 0, count: 64)
  var mode: Mode
  var rules: Rules
  var turn = 1, next = 2, moves = 0, vanished = 0, largest = 0
  var used = [0, 0, 0], passes = 0, seconds = 0
  var ended = false, draw = false
  var history = [String: Int]()
  var random: SplitMix
  var solo: Bool { mode == .endless }
  var cpu: Bool { !solo && mode != .duel && turn == 2 && !ended }
  var key: String {
    cells.map(String.init).joined() + "/\(turn)" + (rules.folds > 0 ? "/\(used)" : "")
  }
  func count(_ color: Int) -> Int { cells.filter { $0 == color }.count }
  var valid: Bool {
    version == 1 && cells.count == 64 && cells.allSatisfy { (0...2).contains($0) }
      && used.count == 3 && used[0] == 0 && used[1] >= 0 && used[2] >= 0
      && (1...2).contains(turn) && (1...2).contains(next)
      && moves >= 0 && seconds >= 0 && vanished >= 0 && vanished % 2 == 0
      && largest >= 0 && largest <= vanished && passes >= 0
      && rules.folds >= 0 && rules.turns >= 0 && rules.minutes >= 0
      && history.values.allSatisfy { $0 > 0 }
  }

  init(_ mode: Mode = .duel, rules: Rules = Rules(), seed: UInt64 = .random(in: 0 ... .max)) {
    self.mode = mode
    self.rules = rules
    random = SplitMix(state: seed)
    if solo {
      for _ in 0..<100 {
        cells = Array(repeating: 0, count: 64)
        refill(12)
        if !legal.isEmpty { return }
      }
      cells = Array(repeating: 0, count: 64)
      for i in [9, 49, 1, 2, 3, 4] { cells[i] = 2 }
      for i in 10...15 { cells[i] = 1 }
    } else {
      cells[27] = 2
      cells[36] = 2
      cells[28] = 1
      cells[35] = 1
      history[key] = 1
    }
  }

  mutating func refill(_ n: Int) {
    var empty = cells.indices.filter { cells[$0] == 0 }
    for _ in 0..<min(n, empty.count) {
      let index = Int.random(in: empty.indices, using: &random)
      cells[empty.remove(at: index)] = next
      next = 3 - next
    }
  }

  func targets(_ move: Move) -> [Int] {
    guard !ended else { return [] }
    var result = [Int]()
    switch move {
    case .fold(let f):
      guard Crease.all.indices.contains(f), solo || rules.folds == 0 || used[turn] < rules.folds
      else { return [] }
      for (i, j) in Crease.all[f].pairs where cells[i] != 0 && cells[i] == cells[j] {
        result.append(i)
        result.append(j)
      }
    case .place(let i):
      guard !solo, cells.indices.contains(i), cells[i] == 0 else { return [] }
      for dx in -1...1 {
        for dy in -1...1 where dx != 0 || dy != 0 {
          var x = i % 8 + dx
          var y = i / 8 + dy
          var line = [Int]()
          while (0..<8).contains(x) && (0..<8).contains(y) {
            let p = y * 8 + x
            if cells[p] == turn {
              result += line
              break
            }
            if cells[p] == 0 { break }
            line.append(p)
            x += dx
            y += dy
          }
        }
      }
    }
    return result
  }

  var legal: [Move] {
    if ended { return [] }
    var actions = Crease.all.indices.map(Move.fold)
    if !solo { actions += cells.indices.map(Move.place) }
    return actions.filter { !targets($0).isEmpty }
  }

  @discardableResult mutating func play(_ move: Move) -> Bool {
    let hit = targets(move)
    guard !hit.isEmpty else { return false }
    moves += 1
    switch move {
    case .place(let i):
      cells[i] = turn
      for p in hit { cells[p] = turn }
    case .fold:
      for p in hit { cells[p] = 0 }
      used[turn] += 1
      vanished += hit.count
      largest = max(largest, hit.count)
    }
    if solo {
      refill(3)
      ended = legal.isEmpty
      return true
    }
    turn = 3 - turn
    if rules.turns > 0 && moves >= rules.turns {
      ended = true
      return true
    }
    let stuck = legal.isEmpty
    if stuck {
      var other = self
      other.turn = 3 - turn
      if other.legal.isEmpty {
        passes += 2
        ended = true
        return true
      }
    }
    record()
    if stuck && !ended {
      passes += 1
      turn = 3 - turn
      record()
    }
    return true
  }

  mutating func record() {
    guard rules.repetition else { return }
    let position = key
    history[position, default: 0] += 1
    if history[position] == 3 {
      draw = true
      ended = true
    }
  }

  func bestMove() -> Move? {
    let options = legal
    guard let first = options.first else { return nil }
    let deadline = ProcessInfo.processInfo.systemUptime + 0.8
    var nodes = 0
    func search(_ game: Game, _ depth: Int, _ low: Int, _ high: Int) -> Int? {
      nodes += 1
      if Task.isCancelled || nodes > 12000 || ProcessInfo.processInfo.systemUptime > deadline {
        return nil
      }
      let diff = game.count(2) - game.count(1)
      if game.ended { return game.draw ? 0 : diff * 1000 }
      if depth == 0 {
        return diff + [0, 7, 56, 63].reduce(0) { $0 + [0, -8, 8][game.cells[$1]] }
      }
      var alpha = low
      var beta = high
      let maximize = game.turn == 2
      var score = maximize ? -100000 : 100000
      for action in game.legal {
        var child = game
        child.play(action)
        guard let value = search(child, depth - 1, alpha, beta) else { return nil }
        score = maximize ? max(score, value) : min(score, value)
        if maximize { alpha = max(alpha, score) } else { beta = min(beta, score) }
        if alpha >= beta { break }
      }
      return score
    }
    var answer = first
    for depth in 1...(mode == .hard ? 8 : mode == .normal ? 2 : 1) {
      var ranked = [(Move, Int)]()
      for action in options {
        var child = self
        child.play(action)
        guard let score = search(child, depth - 1, -100000, 100000) else { return answer }
        ranked.append((action, turn == 2 ? score : -score))
      }
      ranked.sort { $0.1 > $1.1 }
      if mode == .easy { return ranked.prefix(3).randomElement()?.0 }
      answer = ranked[0].0
    }
    return answer
  }
}
