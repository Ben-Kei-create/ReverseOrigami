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
  @State private var resetProgress = false
  private var gold: Color { playing ? Color(uiColor: .jade) : Color(uiColor: .gold) }
  @State private var shop = false
  @AppStorage("covers.v1") private var savedCovers = Data()
  private var l10n: L10n { L10n(language: language) }
  private var collection: CollectionState {
    guard let state = try? JSONDecoder().decode(CollectionState.self, from: savedCovers),
      state.valid
    else { return CollectionState() }
    return state
  }
  private func updateCollection(_ change: (inout CollectionState) -> Void) {
    var state = collection
    change(&state)
    if let data = try? JSONEncoder().encode(state) { savedCovers = data }
  }
  private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
  private var reduced: Bool { short || reduceMotion }
  private var interactive: Bool {
    playing && phase == .active && animation == nil && !game.cpu && !game.ended
  }
  private var result: String {
    if game.solo { return l10n.format("match.gameOver", game.moves) }
    if game.draw || game.count(1) == game.count(2) { return l10n("match.draw") }
    return game.count(1) > game.count(2) ? l10n("match.blackWins") : l10n("match.whiteWins")
  }
  private var versionText: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
    let build = info?["CFBundleVersion"] as? String ?? "1"
    return l10n.format("settings.version", version, build)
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
          .accessibilityLabel(l10n("a11y.emblem"))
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
    .environment(\.locale, l10n.locale)
    .sheet(isPresented: $shop) {
      CoverShop(state: collection, l10n: l10n) { cover in updateCollection { $0.equip(cover) } }
    }
    .sheet(isPresented: $settings) { preferences }
    .alert(l10n("alert.corrupt"), isPresented: $corrupt) {
      Button(l10n("common.ok")) { save = Data() }
    }
    .alert(
      l10n("alert.replace"),
      isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })
    ) {
      Button(l10n("alert.replace.start"), role: .destructive) {
        if let replace { start(replace, force: true) }
      }
      Button(l10n("common.cancel"), role: .cancel) {}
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
      Emblem().accessibilityLabel(l10n("a11y.emblem"))
      Text(l10n("app.name")).font(.system(.largeTitle, design: .serif).weight(.medium))
        .minimumScaleFactor(0.7)
      Text(l10n("app.tagline")).tracking(3).font(.caption2).foregroundStyle(gold)
      Divider().padding(.vertical, 5)
      if !save.isEmpty {
        Button {
          guard let g = try? JSONDecoder().decode(Game.self, from: save), g.valid, !g.ended,
            !g.legal.isEmpty
          else {
            corrupt = true
            return
          }
          game = g
          playing = true
          schedule()
        } label: {
          Label(l10n("home.resume"), systemImage: "play.fill")
        }.foregroundStyle(gold)
      }
      Button {
        shop = true
      } label: {
        Label(
          l10n("home.covers") + "   ·   " + l10n.format("home.points", collection.points),
          systemImage: "square.stack.3d.up"
        )
      }.foregroundStyle(gold)
      Button {
        start(.endless)
      } label: {
        Label(l10n("home.endless"), systemImage: "person")
      }
      Button {
        start(.duel)
      } label: {
        Label(l10n("home.duel"), systemImage: "person.2")
      }
      Menu {
        ForEach([Mode.easy, .normal, .hard], id: \.self) { m in
          Button(cpuTitle(m)) { start(m) }
        }
      } label: {
        Label(l10n("home.cpu"), systemImage: "cpu")
      }
      Menu {
        ForEach(0...min(max(0, learned), Lesson.steps.count - 1), id: \.self) { i in
          let l = Lesson.steps[i]
          Button("\(l.chapter)  \(l10n(l.key))") { teach(i) }
        }
      } label: {
        Label(l10n("home.tutorial"), systemImage: "book")
      }
      Divider()
      HStack {
        Text(l10n.format("home.best", best)).monospacedDigit()
        Spacer()
        Button(l10n("home.settings")) { settings = true }
      }.font(.subheadline).foregroundStyle(gold)
    }.font(.headline).buttonStyle(.plain).padding(26).frame(maxWidth: 425)
  }

  func cpuTitle(_ mode: Mode) -> String {
    switch mode {
    case .easy: return l10n("home.cpu.easy")
    case .normal: return l10n("home.cpu.normal")
    case .hard: return l10n("home.cpu.hard")
    default: return mode.rawValue
    }
  }

  func modeTitle(_ mode: Mode) -> String {
    switch mode {
    case .endless: return l10n("home.endless")
    case .duel: return l10n("home.duel")
    case .easy, .normal, .hard: return l10n("home.cpu") + " · " + cpuTitle(mode)
    }
  }

  func limit(_ label: String, _ binding: Binding<Int>, _ values: [Int]) -> some View {
    Picker(label, selection: binding) {
      Text(l10n("settings.unlimited")).tag(0)
      ForEach(values, id: \.self) { Text(String($0)).tag($0) }
    }
  }
  var preferences: some View {
    NavigationStack {
      Form {
        Section(l10n("settings.records")) {
          Text(l10n.format("home.best", best))
          Text(last.isEmpty ? l10n("settings.last.none") : last)
        }
        Picker(l10n("settings.language"), selection: $language) {
          Text(l10n("settings.language.auto")).tag(AppLanguage.auto.rawValue)
          ForEach(AppLanguage.allCases.filter { $0 != .auto }) { item in
            Text(item.nativeName).tag(item.rawValue)
          }
        }
        Toggle(l10n("settings.sound"), isOn: $sound)
        Toggle(l10n("settings.haptics"), isOn: $touch)
        Toggle(l10n("settings.reduceMotion"), isOn: $short)
        Toggle(l10n("settings.hints"), isOn: $marks)
        Toggle(l10n("settings.preview"), isOn: $preview)
        Section(l10n("settings.duel")) {
          Toggle(l10n("settings.repetition"), isOn: $repetition)
          limit(l10n("settings.folds"), $folds, [3, 5, 10])
          limit(l10n("settings.moves"), $turns, [60, 100, 150])
          limit(l10n("settings.minutes"), $minutes, [5, 10, 15])
          Text(l10n("settings.rules.note")).font(.footnote).foregroundStyle(.secondary)
        }
        Section(l10n("settings.about")) {
          Text(versionText)
          Text(l10n("settings.privacy.body")).font(.footnote)
        }
        Section {
          Button(l10n("settings.reset"), role: .destructive) { resetProgress = true }
        }
      }
      .navigationTitle(l10n("home.settings"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { Button(l10n("common.done")) { settings = false } }
      .alert(l10n("settings.reset.confirm"), isPresented: $resetProgress) {
        Button(l10n("settings.reset.action"), role: .destructive) { clearProgress() }
        Button(l10n("common.cancel"), role: .cancel) {}
      }
    }
  }

  func clearProgress() {
    save = Data()
    best = 0
    last = ""
    learned = 0
    savedCovers = Data()
  }

  var instruction: String {
    if game.ended && lesson == nil { return result }
    if !message.isEmpty { return message }
    if let lesson {
      let l = Lesson.steps[lesson]
      if lesson == 15, let first = game.legal.first {
        return "\(game.moves)/3   " + description(first)
      }
      return "\(l.chapter)  ·  " + l10n(l.key)
    }
    if game.cpu { return l10n("match.cpu") }
    return game.solo ? l10n("match.instruction.solo") : l10n("match.instruction.duel")
  }

  var match: some View {
    VStack(spacing: 8) {
      HStack {
        Button {
          leave()
        } label: {
          Label(l10n("match.home"), systemImage: "chevron.left")
        }
        Spacer()
        Text(l10n("app.name")).font(.system(.title2, design: .serif))
        Spacer()
        Text(lesson != nil ? l10n("match.lesson") : modeTitle(game.mode)).font(.caption)
          .lineLimit(1).minimumScaleFactor(0.7)
      }.padding(.horizontal)
      Spacer(minLength: 0)
      HStack(spacing: 18) {
        if game.solo {
          Text(l10n.format("match.score", game.moves))
          Text(l10n.format("match.best", max(best, game.moves)))
          Text(game.next == 2 ? "○ ● ○" : "● ○ ●")
            .accessibilityLabel(game.next == 2 ? l10n("match.white") : l10n("match.black"))
        } else {
          Text("●  \(game.count(1))").foregroundStyle(game.turn == 1 ? gold : .secondary)
            .accessibilityLabel(l10n("match.black") + " \(game.count(1))")
          Text(game.turn == 1 ? l10n("match.black") : l10n("match.white")).font(.caption)
          Text("\(game.count(2))  ○").foregroundStyle(game.turn == 2 ? gold : .secondary)
            .accessibilityLabel(l10n("match.white") + " \(game.count(2))")
          if game.rules.minutes > 0 {
            Text(l10n.format("match.time", max(0, game.rules.minutes * 60 - game.seconds)))
          }
        }
      }.font(.headline.monospacedDigit())
      Text(instruction).font(.subheadline).multilineTextAlignment(.center).frame(minHeight: 44)
        .padding(.horizontal)
      if game.solo && lesson == nil {
        Text(
          l10n.format("home.points", collection.points) + "  ·  " + l10n(collection.selected.titleKey)
        ).font(.caption.monospacedDigit()).foregroundStyle(gold)
      }
      Board(
        game: game, cover: collection.selected, lesson: lesson, animation: animation,
        enabled: interactive, reduced: reduced,
        hint: hint, submit: submit
      )
      .aspectRatio(1, contentMode: .fit)
      .accessibilityLabel(l10n("match.board"))
      .accessibilityHint(l10n("match.board.hint"))
      .accessibilityRepresentation { accessibleActions }
      Text(l10n.format("match.stats", game.moves, game.vanished, game.largest))
        .font(.caption2.monospacedDigit()).foregroundStyle(gold)
      if game.ended && lesson == nil {
        Button(l10n("match.playAgain")) { start(game.mode, force: true) }.buttonStyle(
          .borderedProminent)
      }
      Spacer(minLength: 0)
    }.padding(.vertical, 8)
  }

  var accessibleActions: some View {
    VStack {
      if lesson == 11 { Button(l10n("match.cancelSnap")) { submit(nil) } }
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
    case .place(let i): return l10n.format("match.place", i % 8 + 1, i / 8 + 1)
    case .fold(let f):
      let c = Crease.all[f]
      return l10n.format(
        "match.fold", c.a.x, c.a.y, c.b.x, c.b.y, game.targets(action).count)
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
      message = l10n("match.drag")
      return
    }
    let hit = game.targets(.fold(f))
    let white = hit.filter { game.cells[$0] == 2 }.count
    message =
      hit.isEmpty
      ? l10n("match.noMatches") : l10n.format("match.preview", hit.count - white, white)
    if lesson == 11 { message = l10n("match.pullBack") }
    if lesson == 4 && f == 10 {
      message += l10n("match.checkOutlines")
      holdTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        holding = true
        message = l10n("match.release")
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
        message = l10n("match.followGold")
        return
      }
      if lesson == 2 || lesson == 12 {
        teach(lesson + 1)
        return
      }
      if lesson == 4 && !holding {
        message = l10n("match.holdLine")
        return
      }
    }
    if lesson == 15 && game.legal.first != action {
      message = l10n("match.tryCrease")
      return
    }
    if let action { commit(action) }
  }
  func commit(_ move: Move) {
    guard !game.ended, !game.targets(move).isEmpty else {
      message = l10n("match.invalid")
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
    if passes < game.passes { message = l10n("match.pass") }
    persist()
  }
  func persist() {
    guard lesson == nil else { return }
    if game.solo { best = max(best, game.moves) }
    if game.ended {
      last = "\(modeTitle(game.mode))  ·  \(result)  ·  \(game.moves)"
      save = Data()
    } else if let data = try? JSONEncoder().encode(game) {
      save = data
    } else {
      message = l10n("match.saveFailed")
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
