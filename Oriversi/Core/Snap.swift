import Foundation

enum Snap {
  static func candidate(from start: Point, x: Double, y: Double, current: Int?) -> Int? {
    guard hypot(x - Double(start.x), y - Double(start.y)) >= 0.75 else { return nil }
    for (i, c) in Crease.all.enumerated() where c.a == start || c.b == start {
      let end = c.a == start ? c.b : c.a
      if hypot(x - Double(end.x), y - Double(end.y)) <= (i == current ? 0.60 : 0.40) { return i }
    }
    return nil
  }
}
