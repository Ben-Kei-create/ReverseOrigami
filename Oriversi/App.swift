import SwiftUI

@main
struct OriversiApp: App {
  var body: some Scene {
    WindowGroup { Home().preferredColorScheme(.dark) }
  }
}

struct Emblem: View {
  var angle = 0.0
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Color(uiColor: .paper)
        Color(uiColor: .ink).overlay {
          Path { p in
            p.move(to: .zero)
            p.addLine(to: CGPoint(x: 48, y: 0))
            p.addLine(to: CGPoint(x: 48, y: 48))
            p.closeSubpath()
          }.fill(Color(uiColor: .paper))
        }
      }
      HStack(spacing: 0) {
        Color(uiColor: .ink)
        Color(uiColor: .paper)
      }.rotation3DEffect(.degrees(angle), axis: (1, 0, 0), anchor: .top)
    }.frame(width: 96, height: 96).shadow(color: .black.opacity(0.18), radius: 8, y: 6)
  }
}

struct Home: View {
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @AppStorage("save.v1") var save = Data()
  @AppStorage("best") var best = 0
  @AppStorage("last") var last = ""
  @AppStorage("learned") var learned = 0
  @AppStorage("short") var short = false
  @AppStorage("sound") var sound = true
  @AppStorage("touch") var touch = true
  @AppStorage("marks") var marks = true
  @AppStorage("preview") var preview = true
  @AppStorage("repeat") var repetition = true
  @AppStorage("folds") var folds = 0
  @AppStorage("turns") var turns = 0
  @AppStorage("minutes") var minutes = 0
  @AppStorage("language") var language = "auto"
  @State private var game = Game()
  @State private var playing = false
  @State private var lesson: Int?
  @State private var animation: Move?
  @State private var message = ""
  @State private var settings = false
  @State private var splash = true
  @State private var angle = 0.0
  @State private var vanish = false
  @State private var cpuTask: Task<Void, Never>?
  @State private var corrupt = false
  @State private var replace: Mode?
  @State private var token = UUID()
  @State private var holding = false
  @State private var holdTask: Task<Void, Never>?
  private var gold: Color { playing ? Color(uiColor: .jade) : Color(uiColor: .gold) }
  @State private var shop = false
  @AppStorage("covers.v1") private var savedCovers = Data()
  private var collection: CollectionState {
    (try? JSONDecoder().decode(CollectionState.self, from: savedCovers)) ?? CollectionState()
  }
  private func updateCollection(_ change: (inout CollectionState) -> Void) {
    var state = collection
    change(&state)
    if let data = try? JSONEncoder().encode(state) { savedCovers = data }
  }
  private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
  private var reduced: Bool { short || reduceMotion }
  private var japanese: Bool {
    language == "ja"
      || (language == "auto" && Locale.preferredLanguages.first?.hasPrefix("ja") == true)
  }
  private func t(_ ja: String, _ en: String) -> String { japanese ? ja : en }
  private var interactive: Bool {
    playing && phase == .active && animation == nil && !game.cpu && !game.ended
  }
  private var result: String {
    if game.solo { return "GAME OVER   ·   \(game.moves)" }
    if game.draw || game.count(1) == game.count(2) { return "DRAW" }
    return game.count(1) > game.count(2) ? "BLACK WINS" : "WHITE WINS"
  }

  var body: some View {
    ZStack {
      LinearGradient(
        colors: playing
          ? [Color(uiColor: .paper), Color(red: 0.85, green: 0.82, blue: 0.75)]
          : [Color(uiColor: .jade), Color(red: 0.09, green: 0.21, blue: 0.18)],
        startPoint: .topLeading, endPoint: .bottomTrailing
      ).ignoresSafeArea()
      if splash {
        Emblem(angle: angle).scaleEffect(y: vanish ? 0.01 : 1).opacity(vanish ? 0 : 1)
          .task {
            #if targetEnvironment(simulator)
              if let scene = ProcessInfo.processInfo.environment["ORIVERSI_CAPTURE"] {
                splash = false
                language = "ja"
                if scene == "shop" { shop = true }
                if scene == "fold" {
                  teach(4)
                  animation = .fold(10)
                }
                if scene == "duel" {
                  game = Game()
                  playing = true
                }
                if scene == "lesson" { teach(4) }
                if scene == "endless" {
                  game = Game(.endless, seed: 42)
                  playing = true
                }
                return
              }
            #endif
            if !reduced {
              try? await Task.sleep(for: .milliseconds(150))
              withAnimation(.easeInOut(duration: 0.4)) { angle = 180 }
              try? await Task.sleep(for: .milliseconds(550))
              withAnimation(.easeIn(duration: 0.23)) { vanish = true }
              try? await Task.sleep(for: .milliseconds(230))
            }
            withAnimation { splash = false }
          }
      } else if playing {
        match
      } else {
        menu
      }
    }
    .foregroundStyle(Color(uiColor: playing ? UIColor.ink : UIColor.paper))
    .preferredColorScheme(playing ? .light : .dark)
    .tint(gold)
    .sheet(isPresented: $shop) {
      CoverShop(state: collection, ja: japanese) { cover in updateCollection { $0.equip(cover) } }
    }
    .sheet(isPresented: $settings) { preferences }
    .alert(t("保存データを読み込めません", "Cannot restore game"), isPresented: $corrupt) {
      Button("OK") { save = Data() }
    }
    .alert(
      t("中断したゲームを上書きしますか？", "Replace saved game?"),
      isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })
    ) {
      Button(t("開始", "Start"), role: .destructive) {
        if let replace { start(replace, force: true) }
      }
      Button(t("戻る", "Cancel"), role: .cancel) {}
    }
    .onChange(of: phase) { _, new in
      if new != .active {
        cpuTask?.cancel()
        holdTask?.cancel()
        message = ""
        if let animation { finish(animation) }
        if playing { persist() }
      } else {
        schedule()
      }
    }
    .onReceive(clock) { _ in
      if playing && phase == .active && !game.solo && !game.ended && lesson == nil {
        game.seconds += 1
        if expired && animation == nil {
          game.ended = true
          cpuTask?.cancel()
          persist()
        }
      }
    }
  }

  var menu: some View {
    ViewThatFits(in: .vertical) {
      choices
      ScrollView { choices }
    }
  }
  var choices: some View {
    VStack(spacing: 15) {
      Emblem()
      Text("Oriversi").font(.system(size: 53, weight: .medium, design: .serif))
      Text("FOLD. REVERSE. VANISH.").tracking(3).font(.caption2).foregroundStyle(gold)
      Divider().padding(.vertical, 5)
      if !save.isEmpty {
        Button(t("続きから", "Resume")) {
          guard let g = try? JSONDecoder().decode(Game.self, from: save), g.valid, !g.ended else {
            corrupt = true
            return
          }
          game = g
          playing = true
          schedule()
        }.foregroundStyle(gold)
      }
      Button {
        shop = true
      } label: {
        Label(
          t("裏面カバー", "Covers") + "   ·   \(collection.points) pt", systemImage: "square.stack.3d.up"
        )
      }.foregroundStyle(gold)
      Button("1P    /    ENDLESS") { start(.endless) }
      Button("2P    /    DUEL") { start(.duel) }
      Menu("VS CPU") {
        ForEach([Mode.easy, .normal, .hard], id: \.self) { m in
          Button(m.rawValue.uppercased()) { start(m) }
        }
      }
      Menu(t("チュートリアル", "Tutorial")) {
        ForEach(0...min(max(0, learned), Lesson.steps.count - 1), id: \.self) { i in
          let l = Lesson.steps[i]
          Button("\(l.chapter)  \(t(l.text,l.english))") { teach(i) }
        }
      }
      Divider()
      HStack {
        Text("BEST   \(best)").monospacedDigit()
        Spacer()
        Button(t("設定・記録", "Settings & records")) { settings = true }
      }.font(.subheadline).foregroundStyle(gold)
    }.font(.headline).buttonStyle(.plain).padding(26).frame(maxWidth: 425)
  }

  func limit(_ label: String, _ binding: Binding<Int>, _ values: [Int]) -> some View {
    Picker(label, selection: binding) {
      Text("∞").tag(0)
      ForEach(values, id: \.self) { Text(String($0)).tag($0) }
    }
  }
  var preferences: some View {
    NavigationStack {
      Form {
        Section("RECORDS") {
          Text("BEST   \(best)")
          Text(last)
        }
        Picker("Language", selection: $language) {
          Text("Auto").tag("auto")
          Text("日本語").tag("ja")
          Text("English").tag("en")
        }
        Toggle(t("効果音", "Sound"), isOn: $sound)
        Toggle(t("触覚", "Haptics"), isOn: $touch)
        Toggle(t("動きを短縮", "Reduce motion"), isOn: $short)
        Toggle(t("配置補助", "Placement hints"), isOn: $marks)
        Toggle(t("消滅予告", "Preview"), isOn: $preview)
        Section("DUEL  /  CPU") {
          Toggle(t("同一局面3回で引き分け", "Threefold draw"), isOn: $repetition)
          limit(t("折り回数", "Folds per player"), $folds, [3, 5, 10])
          limit(t("手数", "Moves"), $turns, [60, 100, 150])
          limit(t("時間（分）", "Minutes"), $minutes, [5, 10, 15])
        }
      }.toolbar { Button("OK") { settings = false } }
    }
  }

  var instruction: String {
    if game.ended && lesson == nil { return result }
    if !message.isEmpty { return message }
    if let lesson {
      let l = Lesson.steps[lesson]
      if lesson == 15, let first = game.legal.first {
        return "\(game.moves)/3   " + description(first)
      }
      return "\(l.chapter)  ·  " + t(l.text, l.english)
    }
    if game.cpu { return "CPU …" }
    return game.solo
      ? t("辺と辺を結んで折る", "Drag edge to edge")
      : t("タップで置く  ·  辺と辺を結んで折る", "Tap to place  ·  Drag edge to edge")
  }

  var match: some View {
    VStack(spacing: 8) {
      HStack {
        Button {
          leave()
        } label: {
          Label("Home", systemImage: "chevron.left")
        }
        Spacer()
        Text("Oriversi").font(.system(.title2, design: .serif))
        Spacer()
        Text(lesson != nil ? "LESSON" : game.mode.rawValue.uppercased()).font(.caption)
      }.padding(.horizontal)
      Spacer(minLength: 0)
      HStack(spacing: 18) {
        if game.solo {
          Text("SCORE  \(game.moves)")
          Text("BEST  \(max(best,game.moves))")
          Text(game.next == 2 ? "NEXT  ○ ● ○" : "NEXT  ● ○ ●")
        } else {
          Text("●  \(game.count(1))").foregroundStyle(game.turn == 1 ? gold : .secondary)
          Text(game.turn == 1 ? "BLACK" : "WHITE").font(.caption)
          Text("\(game.count(2))  ○").foregroundStyle(game.turn == 2 ? gold : .secondary)
          if game.rules.minutes > 0 { Text("\(max(0,game.rules.minutes*60-game.seconds))s") }
        }
      }.font(.headline.monospacedDigit())
      Text(instruction).font(.subheadline).multilineTextAlignment(.center).frame(minHeight: 44)
        .padding(.horizontal)
      if game.solo && lesson == nil {
        Text("\(collection.points) pt  ·  " + collection.selected.title(japanese)).font(
          .caption.monospacedDigit()
        ).foregroundStyle(gold)
      }
      Board(
        game: game, cover: collection.selected, lesson: lesson, animation: animation,
        enabled: interactive, reduced: reduced,
        hint: hint, submit: submit
      )
      .aspectRatio(1, contentMode: .fit)
      .accessibilityRepresentation { accessibleActions }
      Text(
        "MOVE  \(game.moves)     /     VANISHED  \(game.vanished)     /     MAX  \(game.largest)"
      )
      .font(.caption2.monospacedDigit()).foregroundStyle(gold)
      if game.ended && lesson == nil {
        Button(t("もう一度", "Play again")) { start(game.mode, force: true) }.buttonStyle(
          .borderedProminent)
      }
      Spacer(minLength: 0)
    }.padding(.vertical, 8)
  }

  var accessibleActions: some View {
    VStack {
      if lesson == 11 { Button(t("吸着を解除", "Cancel snap")) { submit(nil) } }
      ForEach(
        game.legal + (lesson == 2 ? [.place(0)] : lesson == 12 ? [.fold(10)] : []), id: \.self
      ) { action in
        Button(description(action)) {
          holding = true
          submit(action)
        }
      }
    }.disabled(!interactive)
  }

  func description(_ action: Move) -> String {
    switch action {
    case .place(let i): return t("置く", "Place") + " \(i%8+1), \(i/8+1)"
    case .fold(let f):
      let c = Crease.all[f]
      return t("折る", "Fold")
        + " (\(c.a.x),\(c.a.y)) → (\(c.b.x),\(c.b.y))  −\(game.targets(action).count)"
    }
  }

  func start(_ mode: Mode, force: Bool = false) {
    if !save.isEmpty && !force {
      replace = mode
      return
    }
    let rules = Rules(folds: folds, turns: turns, minutes: minutes, repetition: repetition)
    game = Game(mode, rules: rules)
    lesson = nil
    playing = true
    message = ""
    persist()
  }
  func leave() {
    cpuTask?.cancel()
    holdTask?.cancel()
    if let animation { finish(animation) }
    if playing { persist() }
    token = UUID()
    lesson = nil
    playing = false
    message = ""
  }
  func teach(_ i: Int) {
    learned = max(learned, i)
    guard i < Lesson.steps.count else {
      playing = false
      lesson = nil
      return
    }
    if i != 14 || lesson != 13 {
      game = Lesson.steps[i].game
      if i == 14 {
        game = Lesson.steps[13].game
        game.play(.fold(10))
      }
    }
    playing = true
    lesson = i
    message = ""
    holding = false
  }
  func hint(_ f: Int?, _ active: Bool, _ seen: Bool) {
    holdTask?.cancel()
    if !active {
      message = ""
      return
    }
    holding = false
    guard let f else {
      message = t("指を離さず反対の端へ", "Drag to the other edge")
      return
    }
    let hit = game.targets(.fold(f))
    let white = hit.filter { game.cells[$0] == 2 }.count
    message = hit.isEmpty ? t("消える駒がありません", "No matches") : "● −\(hit.count-white)    ○ −\(white)"
    if lesson == 11 { message = t("中央に戻して離そう", "Pull back and release") }
    if lesson == 4 && f == 10 {
      message += t("   点線を確認", "   Check outlines")
      holdTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        holding = true
        message = t("指を離そう", "Release now")
      }
    }
  }

  func submit(_ action: Move?) {
    guard interactive else { return }
    if let lesson {
      let step = Lesson.steps[lesson]
      if lesson == 11 {
        if action == nil { teach(12) }
        return
      }
      if let expected = step.expected, action != expected {
        message = t("金色の印を使おう", "Follow the gold marks")
        return
      }
      if lesson == 2 || lesson == 12 {
        teach(lesson + 1)
        return
      }
      if lesson == 4 && !holding {
        message = t("横線を少し長く保とう", "Hold the line a moment")
        return
      }
    }
    if lesson == 15 && game.legal.first != action {
      message = t("指定の折り線を試そう", "Try the indicated crease")
      return
    }
    if let action { commit(action) }
  }
  func commit(_ move: Move) {
    guard !game.targets(move).isEmpty else {
      message = t("その手は使えません", "Invalid move")
      return
    }
    animation = move
    message = ""
    let id = UUID()
    token = id
    let fold: Bool
    if case .fold = move { fold = true } else { fold = false }
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(reduced ? 100 : fold ? 860 : 260))
      guard token == id, animation == move else { return }
      finish(move)
      schedule()
    }
  }
  var expired: Bool {
    game.rules.minutes > 0 && game.seconds >= game.rules.minutes * 60 && !game.solo
  }
  func finish(_ move: Move) {
    animation = nil
    token = UUID()
    let passes = game.passes
    guard game.play(move) else { return }
    if game.solo && lesson == nil {
      updateCollection { $0.credit(game, training: false) }
    }
    if let lesson {
      if lesson == 15 && game.moves < 3 {
        if game.ended { teach(15) }
        return
      }
      if lesson == 16 && game.moves < 2 && !game.ended { return }
      teach(lesson + 1)
      return
    }
    if expired { game.ended = true }
    if passes < game.passes { message = "PASS" }
    persist()
  }
  func persist() {
    guard lesson == nil else { return }
    if game.solo { best = max(best, game.moves) }
    if game.ended {
      last = "\(game.mode.rawValue.uppercased())  ·  \(result)  ·  \(game.moves)"
      save = Data()
    } else if let data = try? JSONEncoder().encode(game) {
      save = data
    } else {
      message = t("保存できません", "Save failed")
    }
  }
  func schedule() {
    guard playing, game.cpu, animation == nil, phase == .active else { return }
    cpuTask?.cancel()
    let snapshot = game
    cpuTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(320))
      guard !Task.isCancelled else { return }
      let worker = Task.detached(priority: .userInitiated) { snapshot.bestMove() }
      let choice = await withTaskCancellationHandler(
        operation: { await worker.value }, onCancel: { worker.cancel() })
      guard !Task.isCancelled, playing, snapshot.id == game.id, snapshot.moves == game.moves,
        game.cpu, let choice
      else { return }
      commit(choice)
    }
  }
}
