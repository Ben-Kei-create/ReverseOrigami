import SwiftUI

extension Cover {
  var palette: [UIColor] {
    let hex: [Int]
    switch self {
    case .linen: hex = [0xD1BB91, 0xF7EBD0, 0xE6D6B5]
    case .indigo: hex = [0x142748, 0x56779C, 0x284770]
    case .vermilion: hex = [0x762738, 0xF1AD79, 0xB9493E]
    case .gilded: hex = [0x152322, 0xE3BE79, 0x976B32]
    }
    return hex.map {
      UIColor(
        red: CGFloat($0 >> 16) / 255, green: CGFloat(($0 >> 8) & 255) / 255,
        blue: CGFloat($0 & 255) / 255, alpha: 1)
    }
  }

  var titleKey: String { "cover.\(rawValue)" }

  // Each square consists of two triangular facets.
  func facets(_ x: Int, _ y: Int) -> (Bool, Int, Int) {
    let odd = (x + y) % 2 == 1
    switch self {
    case .linen: return (true, 2, 1)
    case .indigo: return (x % 2 == 0, y % 2 == 0 ? 1 : 2, 0)
    case .vermilion: return (odd, x % 2 == 0 ? 0 : 1, 2)
    case .gilded: return (odd, (x + 2 * y) % 4 == 0 ? 1 : 0, odd ? 2 : 0)
    }
  }
}

struct CoverShop: View {
  let state: CollectionState
  let l10n: L10n
  let equip: (Cover) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var pending: Cover?

  var body: some View {
    NavigationStack {
      List {
        Section {
          Text(l10n("shop.blurb")).font(.subheadline)
        }
        ForEach(Cover.allCases, id: \.self) { cover in
          let owned = state.owned.contains(cover)
          let active = cover == state.selected
          Button {
            if owned { equip(cover) } else { pending = cover }
          } label: {
            HStack(spacing: 14) {
              Canvas { context, size in
                let colors = cover.palette
                for x in 0..<6 {
                  for y in 0..<4 {
                    let (slash, a, b) = cover.facets(x, y)
                    let r = CGRect(x: CGFloat(x * 12), y: CGFloat(y * 12), width: 12, height: 12)
                    context.fill(Path(r), with: .color(Color(uiColor: colors[b])))
                    var triangle = Path()
                    triangle.move(to: CGPoint(x: r.minX, y: r.minY))
                    triangle.addLine(to: CGPoint(x: r.maxX, y: r.minY))
                    triangle.addLine(to: CGPoint(x: slash ? r.minX : r.maxX, y: r.maxY))
                    triangle.closeSubpath()
                    context.fill(triangle, with: .color(Color(uiColor: colors[a])))
                  }
                }
              }.frame(width: 72, height: 48).clipShape(RoundedRectangle(cornerRadius: 5))
                .accessibilityHidden(true)
              Text(l10n(cover.titleKey))
              Spacer()
              if active {
                Image(systemName: "checkmark.circle.fill").accessibilityLabel(l10n("shop.equipped"))
              } else {
                Text(owned ? l10n("shop.use") : l10n.format("home.points", cover.price))
              }
            }
          }
          .disabled(active || (!owned && state.points < cover.price))
          .accessibilityLabel(shopLabel(cover, owned: owned, active: active))
        }
      }
      .navigationTitle(l10n("home.covers") + " · " + l10n.format("home.points", state.points))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { Button(l10n("common.done")) { dismiss() } }
      .alert(
        l10n("shop.redeem.title"),
        isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
        presenting: pending
      ) { item in
        Button(l10n("shop.redeem.action")) { equip(item) }
        Button(l10n("common.cancel"), role: .cancel) {}
      } message: { item in
        Text(l10n(item.titleKey) + "   ·   " + l10n.format("home.points", item.price))
      }
    }.preferredColorScheme(.light).tint(Color(uiColor: .jade))
  }

  private func shopLabel(_ cover: Cover, owned: Bool, active: Bool) -> String {
    let title = l10n(cover.titleKey)
    if active { return title + ", " + l10n("shop.equipped") }
    if owned { return title + ", " + l10n("shop.use") }
    return title + ", " + l10n.format("home.points", cover.price)
  }
}
