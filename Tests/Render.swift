import AppKit
import SwiftUI

// The test process overrides its own appearance only. Render the same view
// in both directions so a palette frozen at launch fails the test.
@main @MainActor struct Render {
  static func main() throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let suite = "XRoute.Render." + UUID().uuidString
    let preferences = UserDefaults(suiteName: suite)!
    defer { preferences.removePersistentDomain(forName: suite) }
    let m = Model(preferences: preferences)
    precondition(m.theme == .system && m.theme.appearance == nil)
    m.language = CommandLine.arguments.contains("--zh") ? .chinese : .english
    let output = URL(fileURLWithPath: ".build/themes", isDirectory: true)
      .appendingPathComponent(m.language.rawValue)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    func render<V: View>(_ name: String, _ content: V, size: NSSize? = nil) throws {
      let view = NSHostingView(rootView: content)
      let frame = NSRect(origin: .zero, size: size ?? view.fittingSize)
      let w = NSWindow(
        contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
      w.contentView = view
      view.frame = frame
      w.alphaValue = 0
      w.orderFrontRegardless()
      defer { w.orderOut(nil) }
      var levels: [CGFloat] = []
      let modes: [AppTheme] = m.themesUnlocked ? [.light, .dark, .light, .matrix, .neon] : [.light, .dark, .light]
      for mode in modes {
        m.theme = mode
        precondition(app.appearance?.name == (mode == .light ? .aqua : .darkAqua))
        w.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.15))
        view.layoutSubtreeIfNeeded()
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        // Sample the surface away from the menu's transparent rounded corners.
        let sample = rep.colorAt(x: 40, y: 5)!.usingColorSpace(.sRGB)!
        levels.append(sample.brightnessComponent)
        // Check the card itself, since the sidebar already followed the hidden themes.
        if name == "hidden-settings", mode == .matrix || mode == .neon {
          let card = rep.colorAt(x: rep.pixelsWide / 2, y: rep.pixelsHigh / 5)!
            .usingColorSpace(.sRGB)!
          // Compare channel order to tolerate display profile conversions.
          let green = card.greenComponent > card.blueComponent && card.blueComponent > card.redComponent
          let violet = card.blueComponent > card.redComponent && card.redComponent > card.greenComponent
          guard mode == .matrix ? green : violet else {
            throw Problem("Settings card did not switch to \(mode)")
          }
        }
        let suffix = mode.rawValue
        try rep.representation(using: .png, properties: [:])!.write(
          to: output.appendingPathComponent("\(name)-\(suffix).png"))
      }
      print(name, levels)
      guard levels[0] > 0.85, levels[1] < 0.35, levels[2] > 0.85 else {
        throw Problem("Appearance did not change in \(name)")
      }
    }
    // Keep the main previews independent of the local network and saved rules.
    m.snapshot = Snapshot(ports: [
      Port(id: "en0", name: "Wi-Fi", ip: "192.0.2.24", mask: "255.255.255.0",
           gateway: "192.0.2.1", dns: ["192.0.2.1"], medium: .wifi),
      Port(id: "en7", name: "USB Ethernet", ip: "10.0.1.24", mask: "255.255.255.0",
           gateway: "10.0.1.1", dns: ["10.0.1.2"], medium: .ethernet),
    ])
    m.config = Config(rules: [
      Rule(value: "10.0.0.0/8"), Rule(value: "docs.example.org"),
      Rule(value: "198.51.100.42"), Rule(value: "172.16.0.0/12", enabled: false),
    ])
    for page in Page.allCases {
      m.page = page
      try render("\(page)", Root(m: m), size: NSSize(width: 1000, height: 725))
    }
    m.theme = .dark
    precondition(Model(preferences: preferences).theme == .dark)
    m.theme = .system
    precondition(app.appearance == nil && Model(preferences: preferences).theme == .system)
    try render("editor", Editor(m: m, rule: nil))
    try render("confirm", Preview(m: m))
    try render("info", Info(m: m))
    m.phase = .running
    m.page = .overview
    try render("active", Root(m: m), size: NSSize(width: 1000, height: 725))
    try render("menu", QuickPanel(m: m, action: { _ in }))
    let connected = m.snapshot
    m.snapshot.ports[0] = Port(id: "en0", name: "Wi-Fi", medium: .wifi)
    m.phase = .lanOnly
    try render("fallback", Root(m: m), size: NSSize(width: 940, height: 705))
    m.snapshot = connected
    m.phase = .running
    m.page = .inspect
    m.query = "docs.example.org"
    m.results = [
      CheckResult(id: "198.51.100.42", device: "en7", gateway: "10.0.1.1", expected: "en7"),
      CheckResult(id: "198.51.100.43", device: "en0", gateway: "192.0.2.1", expected: "en7"),
    ]
    try render("comparison", Root(m: m), size: NSSize(width: 940, height: 705))
    m.results = []
    m.query = ""
    m.page = .settings
    try render("settings-locked", Root(m: m), size: NSSize(width: 940, height: 705))
    m.phase = .idle
    m.config = Config()
    m.snapshot = Snapshot(ports: [
      Port(id: "en0", name: "Wi-Fi", medium: .wifi),
      Port(id: "en7", name: "USB 10/100/1000 LAN", dns: ["192.168.1.1"], medium: .ethernet),
    ])
    try render("settings-example", Root(m: m), size: NSSize(width: 940, height: 705))
    m.snapshot = Snapshot(ports: [
      Port(id: "en0", name: "Ethernet", ip: "192.168.218.11", mask: "255.255.255.0",
           gateway: "192.168.218.254", medium: .ethernet),
      Port(id: "en1", name: "Wi-Fi", medium: .wifi),
    ])
    var legacy = Config(wan: "en0", lan: "en7", interfaceVersion: nil)
    legacy.validateInterfaces(in: m.snapshot)
    m.config = legacy
    precondition(m.wan.ip.isEmpty && m.lan.ip == "192.168.218.11")
    try render("ethernet-en0", HStack(spacing: 16) {
      PortCard(port: m.wan, isWAN: true)
      PortCard(port: m.lan, isWAN: false)
    }.frame(width: 747).padding(14).background(Color.back))
    m.snapshot = Snapshot(ports: [
      Port(id: "en0", name: "Wi-Fi", ip: "10.2.1.8", mask: "255.255.255.0",
           gateway: "10.2.1.1", dns: ["10.2.1.1"], medium: .wifi),
      Port(id: "en7", name: "USB 10/100/1000 LAN", ip: "192.168.1.12", mask: "255.255.255.0",
           gateway: "192.168.1.1", dns: ["192.168.1.1"], medium: .ethernet),
    ])
    m.config = Config(wan: "en7", lan: "en0", onDisconnect: .stop, rules: [Rule(value: "10.0.0.0/8")])
    precondition(m.wan.medium == .ethernet && m.lan.medium == .wifi)
    let size = NSSize(width: 940, height: 705)
    try render("reverse-settings", Root(m: m), size: size)
    try render("reverse-confirm", Preview(m: m))
    m.page = .overview
    m.phase = .running
    try render("reverse-home", Root(m: m), size: size)
    try render("reverse-menu", QuickPanel(m: m, action: { _ in }))
    try render("advanced-menu", QuickPanel(m: m, advanced: true, action: { _ in }))
    m.theme = .system
    precondition(!m.themesUnlocked)
    for i in 0..<6 { m.tapVersion(now: Double(i) * 0.2) }
    m.tapVersion(now: 3)
    precondition(!m.themesUnlocked)
    for i in 1...6 { m.tapVersion(now: 3 + Double(i) * 0.2) }
    precondition(m.themesUnlocked && m.theme == .matrix)
    let restored = Model(preferences: preferences)
    precondition(restored.theme == .matrix && restored.themesUnlocked)
    try render("hidden-home", Root(m: m), size: size)
    m.page = .settings
    try render("hidden-settings", Root(m: m), size: size)
    precondition(Model(preferences: preferences).theme == .neon)
    try render("hidden-menu", QuickPanel(m: m, action: { _ in }))
    try render("hidden-confirm", Preview(m: m))
    m.theme = .system
    precondition(Model(preferences: preferences).themesUnlocked)
    m.phase = .idle
    m.page = .inspect
    precondition((try? Rule.normalize("127.0.0.1")) == nil)
    for input in [" LOCALHOST ", "127.0.0.1"] {
      m.query = input
      m.check()
      let deadline = Date().addingTimeInterval(5)
      while m.checking && Date() < deadline {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
      }
      precondition(m.results.first?.device == "lo0" && m.routeReply != nil, m.checkError)
    }
    try render("loopback", Root(m: m), size: size)
    for ip in ["1.1.1.1", "8.8.8.8", "10.0.0.1"] {
      m.results = [CheckResult(id: ip, device: "en0", gateway: "", expected: "en0")]
      precondition((m.routeReply == nil) == (ip == "10.0.0.1"))
    }
    precondition(m.foundReply && m.treats == 0)
    for _ in 0..<4 { m.feedCat() }
    m.openUniverse()
    let saved = Model(preferences: preferences)
    precondition(saved.treats == 3 && saved.visitedSpace && saved.foundReply)
    try render("album", PawAlbum(m: m).frame(width: 434).padding(28).background(Color.adaptive(0xFFFFFF, 0x141414)))
    print("PASS • appearance, unlock, persistence and route replies")
  }
}
