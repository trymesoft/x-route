import AppKit
import SwiftUI
import SystemConfiguration

enum AppTheme: String, CaseIterable {
  case system, light, dark, matrix, neon

  var appearance: NSAppearance? {
    switch self {
    case .system: nil
    case .light: NSAppearance(named: .aqua)
    case .dark, .matrix, .neon: NSAppearance(named: .darkAqua)
    }
  }

  var title: String {
    switch self {
    case .system: L("System")
    case .light: L("Light")
    case .dark: L("Dark")
    case .matrix: L("Matrix")
    case .neon: L("Neon")
    }
  }

  var icon: String {
    switch self {
    case .system: "display"
    case .light: "sun.max"
    case .dark: "moon"
    case .matrix: "terminal"
    case .neon: "waveform"
    }
  }
}

enum Page: String, CaseIterable {
  var title: String { L(rawValue) }
  case overview = "Overview"
  case rules = "Rules"
  case inspect = "Route Check"
  case settings = "Settings"
  var icon: String {
    switch self {
    case .overview: "square.grid.2x2"
    case .rules: "list.bullet.rectangle"
    case .inspect: "point.topleft.down.to.point.bottomright.curvepath"
    case .settings: "gearshape"
    }
  }
}
enum Phase: String {
  var title: String { L(rawValue) }
  case idle = "Routing off"
  case starting = "Starting routing"
  case running = "Routing on"
  case lanOnly = "LAN only"
  var active: Bool { self == .running || self == .lanOnly }
  case stopping = "Restoring routes"
}
enum Panel: Identifiable {
  case preview
  case edit(Rule?)
  case info
  var id: String {
    switch self {
    case .preview: "preview"
    case .edit: "edit"
    case .info: "info"
    }
  }
}
struct CheckResult: Identifiable {
  let id: String, device: String, gateway: String, expected: String
}
func systemLookup(_ domain: String) throws -> [Block] {
  var hints = addrinfo()
  hints.ai_family = AF_INET
  var res: UnsafeMutablePointer<addrinfo>?
  guard getaddrinfo(domain, nil, &hints, &res) == 0 else {
    throw Problem(L("System DNS could not resolve this name. For an internal domain, add a rule and start routing."))
  }
  defer { freeaddrinfo(res) }
  var found = Set<Block>()
  while let p = res {
    let addr = UnsafeRawPointer(p.pointee.ai_addr).load(as: sockaddr_in.self)
    if let b = Block(Block.format(UInt32(bigEndian: addr.sin_addr.s_addr))) { found.insert(b) }
    res = p.pointee.ai_next
  }
  return found.sorted { $0.address < $1.address }
}

@MainActor final class Model: ObservableObject {
  private let preferences: UserDefaults
  var languageChanged: (() -> Void)?
  @Published var language: AppLanguage {
    didSet {
      preferences.set(language.rawValue, forKey: "appLanguage")
      AppLanguage.current = language
      languageChanged?()
    }
  }
  @Published var theme: AppTheme {
    didSet {
      preferences.set(theme.rawValue, forKey: "appTheme")
      NSApp.appearance = theme.appearance
    }
  }
  @Published private(set) var treats: Int
  @Published private(set) var visitedSpace: Bool
  @Published private(set) var foundReply: Bool
  func feedCat() {
    guard treats < 3 else { return }
    treats += 1
    preferences.set(treats, forKey: "catTreats")
  }
  @Published private(set) var themesUnlocked: Bool
  private var lastTap = -Double.infinity
  private var taps = 0
  func tapVersion(now: Double = ProcessInfo.processInfo.systemUptime) {
    taps = now - lastTap <= 0.8 ? taps + 1 : 1
    lastTap = now
    guard taps == 7 else { return }
    taps = 0
    themesUnlocked = true
    preferences.set(true, forKey: "themesUnlocked")
    theme = theme == .matrix ? .neon : .matrix
  }
  @Published var page = Page.overview
  @Published var panel: Panel?
  @Published var error: String?
  @Published var snapshot = Snapshot.read()
  let traffic = TrafficMeter()
  @Published var showingUniverse = false
  @Published var phase = Phase.idle {
    didSet {
      traffic.transition(from: oldValue, to: phase, now: ProcessInfo.processInfo.systemUptime)
    }
  }
  @Published var config: Config
  @Published var query = ""
  @Published var results = [CheckResult]()
  @Published var checking = false
  @Published var checkError = ""
  @Published var updated = Date()
  private var request: Request?
  private let path = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
      "XRoute/config.json")
  var locked: Bool { phase != .idle }
  // Keep the UI, route checks and privileged helper on the same devices for this session.
  var selectedConfig: Config { request?.config ?? snapshot.resolved(config) }
  var wan: Port { snapshot.port(selectedConfig.wan) }
  var lan: Port { snapshot.port(selectedConfig.lan) }
  var routeSummary: String {
    if phase == .lanOnly {
      return wan.id.isEmpty ? L("Using %@", lan.displayName) : L("Routing will resume when %@ reconnects", wan.id)
    }
    return L("WAN %@   LAN %@", wan.displayName, lan.displayName)
  }
  var servers: [String] { config.customDNS.isEmpty ? lan.dns : [config.customDNS] }
  var notify: (() -> Void)?
  init(preferences: UserDefaults = .standard) {
    self.preferences = preferences
    let choice = AppLanguage(rawValue: preferences.string(forKey: "appLanguage") ?? "") ?? .system
    language = choice
    AppLanguage.current = choice
    theme = AppTheme(rawValue: preferences.string(forKey: "appTheme") ?? "") ?? .system
    treats = min(3, max(0, preferences.integer(forKey: "catTreats")))
    visitedSpace = preferences.bool(forKey: "visitedSpace")
    foundReply = preferences.bool(forKey: "foundReply")
    themesUnlocked = preferences.bool(forKey: "themesUnlocked")
    config = Config()
    if FileManager.default.fileExists(atPath: path.path) {
      do { config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: path)) } catch {
        self.error = L("Could not read saved settings.\n") + error.localizedDescription
      }
    }
    config.validateInterfaces(in: snapshot)
  }
  func save(_ new: Config) {
    guard !locked else { return }
    do {
      let selected = snapshot.resolved(new)
      guard selected.lan.isEmpty || selected.wan != selected.lan else {
        throw Problem(L("Choose two different interfaces."))
      }
      try FileManager.default.createDirectory(
        at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONEncoder().encode(new).write(to: path, options: .atomic)
      config = new
      results = []
    } catch { self.error = error.localizedDescription }
  }
  func refresh() {
    let now = Snapshot.read()
    if now != snapshot {
      snapshot = now
      results = []
    }
    if !locked {
      var validated = config
      validated.validateInterfaces(in: now)
      if validated != config { config = validated }
    }
    updated = Date()
  }
  func openUniverse() {
    guard panel == nil, error == nil else { return }
    refresh()
    if !visitedSpace {
      visitedSpace = true
      preferences.set(true, forKey: "visitedSpace")
    }
    showingUniverse = true
    poll()
  }
  func poll(advanced: Bool = false) {
    defer {
      if phase.active || showingUniverse || advanced {
        traffic.sample([wan.id, lan.id], now: ProcessInfo.processInfo.systemUptime)
      }
    }
    if Date().timeIntervalSince(updated) > 4 { refresh() }
    if phase == .starting || phase.active, let r = request,
      let store = SCDynamicStoreCreate(nil, "XRoute" as CFString, nil, nil)
    {
      let status = storeValue(store, r.status)
      guard let onlyLAN = status["LANOnly"] as? Bool else { return }
      if r.config.wan.isEmpty, let wan = status["WAN"] as? String, !wan.isEmpty {
        request?.config.wan = wan
        refresh()
      }
      let next: Phase = onlyLAN ? .lanOnly : .running
      if phase != next {
        phase = next
        refresh()
        results = []
        notify?()
      }
    }
  }
  func toggle() {
    if locked {
      stop()
      return
    }
    refresh()
    do {
      _ = try Plan(config, snapshot)
      panel = .preview
    } catch { self.error = error.localizedDescription }
  }
  func stop() {
    guard let r = request else { return }
    phase = .stopping
    notify?()
    try? FileManager.default.removeItem(atPath: r.marker)
  }
  func start() {
    guard !locked else { return }
    panel = nil
    refresh()
    do { _ = try Plan(selectedConfig, snapshot) } catch {
      self.error = error.localizedDescription
      notify?()
      return
    }
    let r = Request(config: selectedConfig, token: UUID(), pid: getpid(), language: AppLanguage.current,
                    pendingWANExclusion: config.wan == Config.automatic ? config.lan : nil)
    let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/RouteSession").path
    guard
      FileManager.default.createFile(
        atPath: r.marker, contents: nil, attributes: [.posixPermissions: 0o600])
    else {
      error = L("Could not create the session file.")
      return
    }
    request = r
    phase = .starting
    results = []
    notify?()
    let prompt = L("XRoute needs administrator access to temporarily set IPv4 routes, DNS and local proxy exceptions.")
    let script = """
      on run argv
          set promptText to item 3 of argv
          set cmd to quoted form of (item 1 of argv) & " " & quoted form of (item 2 of argv)
          with timeout of 604800 seconds
              do shell script cmd with prompt promptText with administrator privileges
          end timeout
      end run
      """
    Task {
      let failure = await Task.detached { () -> String? in
        do {
          let data = try JSONEncoder().encode(r).base64EncodedString()
          _ = try run("/usr/bin/osascript", ["-e", script, helper, data, prompt])
          return nil
        } catch { return error.localizedDescription }
      }.value
      try? FileManager.default.removeItem(atPath: r.marker)
      phase = .idle
      request = nil
      results = []
      refresh()
      if let failure, !failure.contains("(-128)") {
        NSLog("XRoute session error: %@", failure)
        error = failure.components(separatedBy: "execution error: ").last ?? failure
      }
      notify?()
    }
  }
  var routeReply: String? {
    guard results.count == 1 else { return nil }
    switch results[0].id {
    case "127.0.0.1": return L("Round trip complete. Welcome home.")
    case "1.1.1.1": return L("Four ones in a row. No cutting in line.")
    case "8.8.8.8": return L("Four lucky eights. May your packets travel in style.")
    default: return nil
    }
  }
  func check() {
    guard !checking else { return }
    refresh()
    results = []
    checkError = ""
    let cfg = selectedConfig
    let snap = snapshot
    let input = query
    checking = true
    Task {
      do {
        let data = try await Task.detached { () throws -> [CheckResult] in
          // Inspection only. Loopback must never be accepted as a split rule.
          let target = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
          if ["127.0.0.1", "localhost", "localhost."].contains(target) {
            let ip = "127.0.0.1"
            let info = try RouteInfo([ip])
            return [CheckResult(id: ip, device: info.device, gateway: info.gateway, expected: "lo0")]
          }
          let value = try Rule.normalize(input)
          var plan = try Plan(cfg, snap)
          let targets: [Block]
          if let b = Block(value) {
            guard b.bits == 32 else { throw Problem(L("Enter a single IP address or domain.")) }
            targets = [b]
          } else if cfg.domains.contains(value) {
            targets = try resolve(value, servers: plan.servers)
            for b in targets { try plan.include(b) }
          } else {
            targets = try systemLookup(value)
          }
          guard !targets.isEmpty else { throw Problem(L("No IPv4 address found.")) }
          return try targets.map { b in
            let info = try RouteInfo([b.ip])
            return CheckResult(
              id: b.ip, device: info.device, gateway: info.gateway, expected: plan.expected(b))
          }
        }.value
        if query == input && selectedConfig == cfg && snapshot == snap {
          results = data
          if !foundReply && routeReply != nil {
            foundReply = true
            preferences.set(true, forKey: "foundReply")
          }
        }
      } catch { checkError = error.localizedDescription }
      checking = false
    }
  }
}
