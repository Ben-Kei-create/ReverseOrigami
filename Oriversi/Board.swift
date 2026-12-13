import AudioToolbox
import SceneKit
import SwiftUI

extension UIColor {
  static let jade = UIColor(red: 49 / 255, green: 89 / 255, blue: 77 / 255, alpha: 1)
  static let paper = UIColor(red: 245 / 255, green: 241 / 255, blue: 232 / 255, alpha: 1)
  static let gold = UIColor(red: 212 / 255, green: 182 / 255, blue: 122 / 255, alpha: 1)
  static let ink = UIColor(white: 0.09, alpha: 1)
}

struct Board: UIViewRepresentable {
  let game: Game
  let cover: Cover
  let lesson: Int?
  let animation: Move?
  let enabled: Bool
  let reduced: Bool
  let hint: (Int?, Bool, Bool) -> Void
  let submit: (Move?) -> Void
  @AppStorage("marks") var marks = true
  @AppStorage("preview") var preview = true
  @AppStorage("sound") var sound = true
  @AppStorage("touch") var touch = true

  func makeUIView(context: Context) -> Table {
    let view = Table(frame: .zero)
    view.setup()
    return view
  }
  func updateUIView(_ view: Table, context: Context) {
    view.model = self
    let key =
      "\(cover.rawValue)-\(enabled)-\(game.id)-\(game.moves)-\(String(describing:animation))-\(marks)-\(preview)-\(String(describing:lesson))"
    if !enabled { view.clear() }
    if key != view.key {
      view.key = key
      view.clear()
      view.render()
    }
  }
}

final class Table: SCNView {
  var model: Board!
  var key = ""
  private let surface = SCNNode(), trace = SCNNode()
  private var anchor: Point?, snapped: Int?, down: CGPoint?
  private var dragged = false, seen = false
  private let feedback = UIImpactFeedbackGenerator(style: .light)
  private var lastClick: TimeInterval = 0

  // Fit the eight playable columns to the view, reserving a margin for edge touches.
  override func layoutSubviews() {
    super.layoutSubviews()
    guard let camera = pointOfView?.camera, bounds.width > 0, bounds.height > 0 else { return }
    let a = projectPoint(SCNVector3(-4, 0, 0))
    let b = projectPoint(SCNVector3(4, 0, 0))
    let measured = Double(abs(b.x - a.x))
    let desired = Double(min(bounds.width, bounds.height)) * 8 / 8.75
    let scale = camera.orthographicScale * measured / desired
    if (4.0...9.0).contains(scale), abs(measured - desired) > 1 {
      camera.orthographicScale = scale
    }
  }

  func setup() {
    scene = SCNScene()
    backgroundColor = .clear
    isOpaque = false
    antialiasingMode = .multisampling4X
    let root = scene!.rootNode
    let eye = SCNNode()
    eye.camera = SCNCamera()
    eye.camera?.usesOrthographicProjection = true
    eye.camera?.orthographicScale = 4.375
    eye.position = SCNVector3(0, -8, 20)
    eye.look(at: SCNVector3Zero)
    root.addChildNode(eye)
    pointOfView = eye
    for type in [SCNLight.LightType.ambient, .directional] {
      let lamp = SCNNode()
      lamp.light = SCNLight()
      lamp.light?.type = type
      lamp.light?.intensity = type == .ambient ? 430 : 590
      lamp.position = SCNVector3(-5, 7, 10)
      lamp.look(at: SCNVector3Zero)
      root.addChildNode(lamp)
    }
    root.addChildNode(surface)
    root.addChildNode(trace)
    node(
      SCNBox(width: 8.18, height: 8.18, length: 0.24, chamferRadius: 0.08), .init(0, -0.05, -0.24),
      .ink, root)
    node(
      SCNBox(width: 8.12, height: 8.12, length: 0.1, chamferRadius: 0.035), .init(0, 0, -0.095),
      .gold, root)
  }

  @discardableResult private func node(
    _ geo: SCNGeometry, _ position: SCNVector3, _ color: UIColor, _ parent: SCNNode
  ) -> SCNNode {
    let material = SCNMaterial()
    material.diffuse.contents = color
    material.isDoubleSided = true
    geo.materials = [material]
    let n = SCNNode(geometry: geo)
    n.position = position
    parent.addChildNode(n)
    return n
  }

  private func world(_ p: Point) -> SCNVector3 { .init(Float(p.x - 4), Float(4 - p.y), 0.16) }

  func render() {
    surface.childNodes.forEach { $0.removeFromParentNode() }
    let game = model.game
    let expected =
      model.lesson == 15 ? game.legal.first : model.lesson.flatMap { Lesson.steps[$0].expected }
    var folding: Crease?
    if case .fold(let f) = model.animation { folding = Crease.all[f] }
    let hinge = SCNNode()
    surface.addChildNode(hinge)
    if let c = folding {
      var pivot = world(c.a)
      pivot.z = 0.14
      hinge.position = pivot
      hinge.pivot = SCNMatrix4MakeTranslation(pivot.x, pivot.y, pivot.z)
    }
    let palette = model.cover.palette
    let hit = model.animation.map { game.targets($0) } ?? []
    let preview = snapped.map { game.targets(.fold($0)) } ?? []
    let duration = model.reduced ? 0.04 : 0.32
    for i in 0..<64 {
      let x = i % 8
      let y = i / 8
      let center = SCNVector3(Float(x) - 3.5, 3.5 - Float(y), 0.07)
      let corners = [Point(x, y), Point(x + 1, y), Point(x + 1, y + 1), Point(x, y + 1)]
      // A diagonal cuts a cell exactly at two vertices. Keep its disc stationary.
      for moving in [false, true] {
        let vertices = corners.filter { p in
          guard let c = folding else { return !moving }
          let side = c.side(p.x, p.y)
          return moving ? side >= 0 : side <= 0
        }
        guard vertices.count >= 3 else { continue }
        let path = UIBezierPath()
        for (j, p) in vertices.enumerated() {
          let u = world(p)
          let point = CGPoint(x: CGFloat(u.x), y: CGFloat(u.y))
          if j == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.close()
        let sheet = moving ? hinge : surface
        // The face is matte. Lighting affects the edge, the reverse and the pieces.
        let shape = SCNShape(path: path, extrusionDepth: 0.042)
        let shade = CGFloat(x + y) / 14
        let green = UIColor(
          red: 0.12 - 0.05 * shade, green: 0.37 - 0.13 * shade, blue: 0.30 - 0.10 * shade, alpha: 1)
        node(shape, .init(0, 0, -0.021), green, sheet)
        shape.firstMaterial?.lightingModel = .constant
        for (j, p) in vertices.enumerated() {
          let a = world(p)
          let b = world(vertices[(j + 1) % vertices.count])
          let length = hypot(b.x - a.x, b.y - a.y)
          let edge = SCNBox(width: CGFloat(length), height: 0.014, length: 0.003, chamferRadius: 0)
          node(
            edge, .init((a.x + b.x) / 2, (a.y + b.y) / 2, 0.002),
            UIColor(red: 0.41, green: 0.55, blue: 0.46, alpha: 1), sheet
          ).eulerAngles.z = atan2(b.y - a.y, b.x - a.x)
          edge.firstMaterial?.lightingModel = .constant
        }
        if moving {
          // Split only complete tiles. A cut tile already follows the fold diagonal.
          let (slash, top, bottom) = model.cover.facets(x, y)
          let facets =
            vertices.count == 3
            ? [vertices]
            : (slash
              ? [[corners[0], corners[1], corners[3]], [corners[1], corners[2], corners[3]]]
              : [[corners[0], corners[1], corners[2]], [corners[0], corners[2], corners[3]]])
          for (index, points) in facets.enumerated() {
            let reverse = UIBezierPath()
            for (j, p) in points.enumerated() {
              let v = world(p)
              let point = CGPoint(x: CGFloat(v.x), y: CGFloat(v.y))
              if j == 0 { reverse.move(to: point) } else { reverse.addLine(to: point) }
            }
            reverse.close()
            let face = SCNShape(path: reverse, extrusionDepth: 0.002)
            node(face, .init(0, 0, -0.045), palette[index == 0 ? top : bottom], hinge)
            face.firstMaterial?.specular.contents = UIColor(
              white: model.cover == .gilded ? 0.65 : 0.12, alpha: 1)
          }
        }
      }
      let moving =
        folding.map { $0.sign * ($0.nx * (2 * x + 1) + $0.ny * (2 * y + 1) - 2 * $0.k) > 0 }
        ?? false
      let parent = moving ? hinge : surface
      let color = game.cells[i]
      if color != 0 {
        let contact = SCNCylinder(radius: 0.402, height: 0.004)
        let shadow = node(
          contact, .init(center.x + 0.024, center.y - 0.032, 0.006),
          UIColor.black.withAlphaComponent(0.38), parent)
        shadow.eulerAngles.x = .pi / 2
        let disc = SCNCylinder(radius: 0.385, height: 0.12)
        disc.radialSegmentCount = 64
        let piece = node(disc, center, color == 1 ? .ink : .paper, parent)
        piece.eulerAngles.x = .pi / 2
        disc.firstMaterial?.specular.contents = UIColor(white: 0.28, alpha: 1)
        let rim = SCNTorus(ringRadius: 0.37, pipeRadius: 0.012)
        node(rim, .init(0, 0.057, 0), color == 1 ? UIColor(white: 0.27, alpha: 1) : .paper, piece)

        if moving {
          // Inverted ink on the reverse side of the paper.
          let reverse = SCNCylinder(radius: 0.38, height: 0.025)
          let back = node(
            reverse, .init(center.x, center.y, -0.056), color == 1 ? .paper : .ink, parent)
          back.eulerAngles.x = .pi / 2
          if hit.contains(i) {
            back.runAction(.sequence([.wait(duration: duration), .scale(to: 0, duration: 0.14)]))
          }
        }
        if hit.contains(i) {
          if folding != nil {
            shadow.runAction(.sequence([.wait(duration: duration), .fadeOut(duration: 0.04)]))
            piece.runAction(
              .sequence([
                .wait(duration: duration), .scale(to: 0, duration: model.reduced ? 0.03 : 0.14),
              ]))
          } else {
            let swap = SCNAction.run { n in
              n.geometry?.firstMaterial?.diffuse.contents = color == 1 ? UIColor.paper : UIColor.ink
            }
            let half = SCNAction.rotateBy(
              x: 0, y: 0, z: .pi / 2, duration: model.reduced ? 0.02 : 0.12)
            piece.runAction(.sequence([half, swap, half]))
          }
        }
        if preview.contains(i) && (model.preview || model.lesson != nil) {
          for j in 0..<16 {
            let t = Float(j) * Float.pi / 8
            let pos = SCNVector3(center.x + 0.43 * cos(t), center.y + 0.43 * sin(t), 0.145)
            node(
              SCNBox(width: 0.042, height: 0.105, length: 0.025, chamferRadius: 0.01), pos, .gold,
              parent
            ).eulerAngles.z = t
          }
        }
      } else if model.animation == .place(i) {
        let n = node(
          SCNCylinder(radius: 0.38, height: 0.12), center, game.turn == 1 ? .ink : .paper, parent)
        n.eulerAngles.x = .pi / 2
      } else if model.animation == nil
        && (expected == .place(i) || (model.marks && !game.targets(.place(i)).isEmpty))
      {
        node(
          SCNSphere(radius: expected == .place(i) ? 0.15 : 0.065), center,
          expected == .place(i) ? .gold : .paper, surface)
      }
    }
    if let c = folding, !model.reduced {
      let norm = sqrt(Float(c.nx * c.nx + c.ny * c.ny))
      let axis = SCNVector3(Float(-c.ny * c.sign) / norm, Float(-c.nx * c.sign) / norm, 0)
      #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["ORIVERSI_CAPTURE"] == "fold" {
          hinge.rotation = SCNVector4(axis.x, axis.y, axis.z, 2.35)
          return
        }
      #endif
      let close = SCNAction.rotate(by: .pi, around: axis, duration: duration)
      close.timingMode = .easeInEaseOut
      hinge.runAction(.sequence([close, .wait(duration: 0.14), close.reversed()]))
    } else if case .fold(let f) = expected {
      for p in [Crease.all[f].a, Crease.all[f].b] {
        node(SCNSphere(radius: 0.13), world(p), .gold, surface)
      }
    }
  }

  private func boardPoint(_ p: CGPoint) -> CGPoint {
    let a = unprojectPoint(.init(Float(p.x), Float(p.y), 0))
    let b = unprojectPoint(.init(Float(p.x), Float(p.y), 1))
    let t = a.z / (a.z - b.z)
    return CGPoint(x: CGFloat(a.x + (b.x - a.x) * t) + 4, y: 4 - CGFloat(a.y + (b.y - a.y) * t))
  }
  func clear() {
    trace.childNodes.forEach { $0.removeFromParentNode() }
    down = nil
    anchor = nil
    snapped = nil
    dragged = false
    seen = false
  }
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard model.enabled, let t = touches.first else { return }
    clear()
    let p = t.location(in: self)
    let q = boardPoint(p)
    down = p
    if model.touch { feedback.prepare() }
    let edge = min(abs(q.x), abs(q.y), abs(q.x - 8), abs(q.y - 8))
    if edge <= min(0.35, 18 * 8.75 / bounds.width), q.x >= -0.35, q.y >= -0.35, q.x <= 8.35,
      q.y <= 8.35
    {
      anchor = Point(Int(q.x.rounded()), Int(q.y.rounded()))
      if model.lesson == 4 && anchor != Point(0, 4) { anchor = nil }
      if anchor != nil { model.hint(nil, true, false) }
    }
  }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard model.enabled, let p = touches.first?.location(in: self), let down else { return }
    if hypot(p.x - down.x, p.y - down.y) >= 8 { dragged = true }
    guard dragged, let start = anchor else { return }
    let q = boardPoint(p)
    let found = Snap.candidate(from: start, x: Double(q.x), y: Double(q.y), current: snapped)
    var end = SCNVector3(Float(q.x) - 4, 4 - Float(q.y), 0.16)
    if let found {
      let c = Crease.all[found]
      end = world(c.a == start ? c.b : c.a)
    }
    trace.childNodes.forEach { $0.removeFromParentNode() }
    let a = world(start)
    let length = hypot(end.x - a.x, end.y - a.y)
    let bar = SCNBox(width: CGFloat(length), height: 0.045, length: 0.025, chamferRadius: 0.01)
    node(
      bar, .init((a.x + end.x) / 2, (a.y + end.y) / 2, 0.16), found == nil ? .paper : .gold, trace
    ).eulerAngles.z = atan2(end.y - a.y, end.x - a.x)
    if found != snapped {
      snapped = found
      if let found {
        seen = seen || found == 10
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastClick > 0.08 {
          if model.sound { AudioServicesPlaySystemSound(1104) }
          if model.touch { feedback.impactOccurred() }
          lastClick = now
        }
      }
      model.hint(found, true, seen)
      render()
    }
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard model.enabled, let down else { return }
    touchesMoved(touches, with: event)
    let q = boardPoint(down)
    var action = snapped.map(Move.fold)
    if !dragged && q.x >= 0 && q.y >= 0 && q.x < 8 && q.y < 8 {
      action = .place(Int(q.y) * 8 + Int(q.x))
    }
    let cancelled = seen && snapped == nil
    clear()
    render()
    model.hint(nil, false, false)
    if action != nil || cancelled { model.submit(action) }
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    clear()
    render()
    model.hint(nil, false, false)
  }
}
