import Foundation
import XCTest

@testable import Core

final class GameTests: XCTestCase {
  func testOpening() {
    var g = Game()
    XCTAssertEqual(g.count(0), 60)
    XCTAssertEqual(g.count(1), 2)
    XCTAssertEqual(g.count(2), 2)
    XCTAssertEqual(
      g.legal.filter {
        if case .place = $0 { return true }
        return false
      }.count, 4)
    XCTAssertFalse(g.play(.place(0)))
    XCTAssertEqual(g.moves, 0)
    XCTAssertTrue(g.play(.place(19)))
    XCTAssertEqual(g.cells[27], 1)
    XCTAssertEqual(g.count(1), 4)
    XCTAssertEqual(g.count(2), 1)
  }

  func testEightDirections() {
    var g = Game()
    g.cells = Array(repeating: 0, count: 64)
    for d in [-9, -8, -7, -1, 1, 7, 8, 9] {
      g.cells[27 + d] = 2
      g.cells[27 + 2 * d] = 1
    }
    XCTAssertEqual(g.targets(.place(27)).count, 8)
    g.play(.place(27))
    XCTAssertEqual(g.count(1), 17)
  }

  func testGeometry() {
    XCTAssertEqual(Crease.all.count, 40)
    XCTAssertEqual(Crease.all[20].mirror(33), 12)
    XCTAssertEqual(Crease.all[29].mirror(0), 27)
    XCTAssertEqual(Crease.all[29].mirror(17), 17)
    for line in Crease.all {
      XCTAssertFalse(line.pairs.isEmpty)
      var seen = Set<Int>()
      for (a, b) in line.pairs {
        XCTAssertEqual(line.mirror(b), a)
        XCTAssertEqual(line.mirror(a), b)
        XCTAssertTrue(seen.insert(a).inserted && seen.insert(b).inserted)
        XCTAssertTrue((0..<64).contains(b))
      }
    }
  }

  func testPreview() {
    for seed in 0..<60 {
      var g = Game()
      g.cells = Game(.endless, seed: UInt64(seed)).cells
      for f in Crease.all.indices {
        var copy = g
        let hit = g.targets(.fold(f))
        XCTAssertEqual(hit, g.targets(.fold(f)))
        XCTAssertEqual(copy.play(.fold(f)), !hit.isEmpty)
        XCTAssertEqual(hit.count % 2, 0)
        for i in 0..<64 { XCTAssertEqual(copy.cells[i], hit.contains(i) ? 0 : g.cells[i]) }
      }
    }
  }

  func testLessons() {
    var g = Game()
    for (i, l) in Lesson.steps.enumerated() {
      if i != 14 { g = l.game }
      if let m = l.expected {
        let hit = g.targets(m)
        XCTAssertEqual(g.play(m), ![2, 12].contains(i), "step \(i)")
        if i == 4 {
          XCTAssertEqual(Set(hit), [11, 51, 17, 41])
          XCTAssertEqual(g.cells[29], 2)
          XCTAssertEqual(g.cells[37], 1)
        }
      } else {
        for _ in 0..<(i == 16 ? 2 : 3) {
          XCTAssertFalse(g.legal.isEmpty)
          if let m = g.legal.first { g.play(m) }
        }
      }
    }
  }

  func testEndless() throws {
    for seed in 0..<100 {
      var g = Game(.endless, seed: UInt64(seed))
      XCTAssertEqual(g.count(1), 6)
      XCTAssertEqual(g.count(2), 6)
      XCTAssertFalse(g.legal.isEmpty)
      for _ in 0..<5 {
        guard let m = g.legal.first else { break }
        let n = g.count(0)
        let old = g.moves
        let hit = g.targets(m).count
        var restored = try JSONDecoder().decode(Game.self, from: JSONEncoder().encode(g))
        XCTAssertTrue(restored.valid)
        restored.play(m)
        g.play(m)
        XCTAssertEqual(restored.cells, g.cells)
        XCTAssertEqual(g.count(0), n + hit - 3)
        XCTAssertEqual(g.next, old % 2 == 0 ? 1 : 2)
        XCTAssertEqual(g.moves, old + 1)
      }
    }
  }

  func testLimits() {
    var g = Game(.endless)
    g.cells = Array(repeating: 1, count: 64)
    g.cells[0] = 0
    g.cells[1] = 0
    g.refill(3)
    XCTAssertEqual(g.next, 2)
    XCTAssertEqual(g.count(0), 0)
    XCTAssertFalse(g.legal.isEmpty)
    g = Game(rules: Rules(turns: 1))
    g.play(.place(19))
    XCTAssertTrue(g.ended)
    g = Game()
    g.record()
    g.record()
    XCTAssertTrue(g.draw)
    g = Game(rules: Rules(repetition: false))
    g.record()
    g.record()
    XCTAssertFalse(g.draw)
    g.cells = Array(repeating: 1, count: 64)
    XCTAssertTrue(g.play(.fold(0)))
    XCTAssertFalse(g.ended)
    XCTAssertTrue(g.play(.fold(3)))
    g = Lesson.steps[6].game
    g.play(.fold(10))
    XCTAssertEqual(g.passes, 2)
    XCTAssertTrue(g.ended)
  }

  func testCPU() {
    for mode in [Mode.easy, .normal, .hard] {
      var g = Game(mode)
      g.play(.place(19))
      XCTAssertTrue(g.legal.contains(g.bestMove()!))
      g.ended = true
      XCTAssertNil(g.bestMove())
    }
  }
}

extension GameTests {
  func testSnapBothDirections() {
    for (i, c) in Crease.all.enumerated() {
      for (a, b) in [(c.a, c.b), (c.b, c.a)] {
        let x = Double(b.x)
        let y = Double(b.y)
        XCTAssertEqual(Snap.candidate(from: a, x: x, y: y, current: nil), i)
        XCTAssertNil(Snap.candidate(from: a, x: x + 0.5, y: y, current: nil))
        XCTAssertEqual(Snap.candidate(from: a, x: x + 0.5, y: y, current: i), i)
        XCTAssertNil(Snap.candidate(from: a, x: 4, y: 4, current: i))
      }
    }
  }

  func testEndlessTerminalAndCorruptSave() {
    var g = Game(.endless, seed: 0)
    g.cells = Array(repeating: 0, count: 64)
    g.cells[9] = 2
    g.cells[49] = 2
    for seed in 0..<100 {
      var sample = g
      sample.random.state = UInt64(seed)
      sample.play(.fold(10))
      XCTAssertEqual(sample.count(0), 61)
      XCTAssertEqual(sample.moves, 1)
      if sample.ended {
        XCTAssertTrue(sample.legal.isEmpty)
        break
      }
      XCTAssertLessThan(seed, 99)
    }
    g.version = 2
    XCTAssertFalse(g.valid)
    g.version = 1
    g.cells[0] = 3
    XCTAssertFalse(g.valid)
    g.cells.removeFirst()
    XCTAssertFalse(g.valid)
  }
}

extension GameTests {
  func testCoverEconomy() throws {
    var state = CollectionState()
    var game = Game(.endless, seed: 42)
    state.credit(game, training: false)
    game.play(try XCTUnwrap(game.legal.first))
    state.credit(game, training: true)
    var duel = Game()
    duel.play(.place(19))
    state.credit(duel, training: false)
    XCTAssertEqual(state.points, 0)
    state.credit(game, training: false)
    state.credit(game, training: false)
    XCTAssertEqual(state.points, 1)
    state.equip(.indigo)
    XCTAssertEqual(state.selected, .linen)
    for seed in 1..<10 {
      var next = Game(.endless, seed: UInt64(seed))
      next.play(try XCTUnwrap(next.legal.first))
      state.credit(next, training: false)
    }
    state.equip(.indigo)
    XCTAssertEqual(state.points, 0)
    XCTAssertEqual(state.selected, .indigo)
    var restored = try JSONDecoder().decode(CollectionState.self, from: JSONEncoder().encode(state))
    restored.equip(.linen)
    restored.equip(.indigo)
    XCTAssertEqual(restored.selected, .indigo)
    XCTAssertEqual(restored.points, 0)
    XCTAssertFalse(restored.owned.contains(.gilded))
    XCTAssertTrue(restored.valid)
  }
}

extension GameTests {
  func testValidRejectsTamperedSaves() throws {
    var g = Game()
    XCTAssertTrue(g.valid)
    XCTAssertFalse(g.legal.isEmpty)
    let encoded = try JSONEncoder().encode(g)
    XCTAssertTrue(try JSONDecoder().decode(Game.self, from: encoded).valid)

    g.used = [-1, 0, 0]
    XCTAssertFalse(g.valid)
    g = Game()
    g.moves = -1
    XCTAssertFalse(g.valid)
    g = Game()
    g.seconds = -4
    XCTAssertFalse(g.valid)
    g = Game()
    g.vanished = 3
    XCTAssertFalse(g.valid)
    g = Game()
    g.largest = 2
    g.vanished = 0
    XCTAssertFalse(g.valid)
    g = Game()
    g.history[g.key] = 0
    XCTAssertFalse(g.valid)
    g = Game()
    g.cells = Array(repeating: 0, count: 64)
    XCTAssertTrue(g.valid)
    XCTAssertTrue(g.legal.isEmpty)
  }

  func testFoldLimitAndSoloPlace() {
    var g = Game(rules: Rules(folds: 1))
    let openingFold = g.legal.first { if case .fold = $0 { return true }; return false }
    XCTAssertNotNil(openingFold)
    XCTAssertTrue(g.play(openingFold!))
    XCTAssertEqual(g.used, [0, 1, 0])
    if g.turn == 2, let reply = g.legal.first {
      XCTAssertTrue(g.play(reply))
    }
    XCTAssertEqual(g.turn, 1)
    XCTAssertTrue(g.legal.allSatisfy { if case .fold = $0 { return false }; return true })

    var solo = Game(.endless, seed: 7)
    XCTAssertTrue(solo.targets(.place(0)).isEmpty)
    XCTAssertFalse(solo.legal.contains(.place(0)))
    XCTAssertFalse(solo.play(.place(0)))
  }

  func testCreaseEndpointsAndLessonKeys() {
    XCTAssertEqual(Crease.all.count, 40)
    for crease in Crease.all {
      XCTAssertNotEqual(crease.a, crease.b)
      for point in [crease.a, crease.b] {
        XCTAssertTrue((0...8).contains(point.x) && (0...8).contains(point.y))
        XCTAssertTrue(point.x == 0 || point.y == 0 || point.x == 8 || point.y == 8)
      }
    }
    XCTAssertEqual(Lesson.steps.count, 17)
    XCTAssertEqual(Set(Lesson.steps.map(\.key)).count, 17)
    for (i, lesson) in Lesson.steps.enumerated() {
      XCTAssertEqual(lesson.key, String(format: "lesson.%02d", i))
    }
  }

  func testPassGivesTurnBackAndCollectionRejectsNegative() {
    var g = Lesson.steps[6].game
    XCTAssertTrue(g.play(.fold(10)))
    XCTAssertTrue(g.ended)
    XCTAssertEqual(g.passes, 2)

    var state = CollectionState()
    XCTAssertTrue(state.valid)
    state.equip(.gilded)
    XCTAssertEqual(state.selected, .linen)
    XCTAssertTrue(state.valid)
  }
}
