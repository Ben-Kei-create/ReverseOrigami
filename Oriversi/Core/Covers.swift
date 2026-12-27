import Foundation

enum Cover: String, Codable, CaseIterable {
  case linen, indigo, vermilion, gilded
  var price: Int {
    switch self {
    case .linen: return 0
    case .indigo: return 10
    case .vermilion: return 25
    case .gilded: return 50
    }
  }
}

struct CollectionState: Codable {
  private(set) var points = 0
  private(set) var owned: Set<Cover> = [.linen]
  private(set) var selected = Cover.linen
  private var creditedSession: UUID?
  private var creditedMove = 0

  // Called only after the rules engine commits a move.
  mutating func credit(_ game: Game, training: Bool) {
    guard game.solo, !training, game.moves > 0 else { return }
    guard creditedSession != game.id || game.moves > creditedMove else { return }
    points += 1
    creditedSession = game.id
    creditedMove = game.moves
  }

  mutating func equip(_ cover: Cover) {
    if !owned.contains(cover) {
      guard points >= cover.price else { return }
      points -= cover.price
      owned.insert(cover)
    }
    selected = cover
  }

  var valid: Bool {
    points >= 0 && owned.contains(.linen) && owned.contains(selected)
  }
}
