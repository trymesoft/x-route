import AppKit
import SwiftUI

// Run in a separate app bundle so Launch Services applies the real LSUIElement setting.
@main @MainActor struct DockSmoke {
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    Task { @MainActor in
      for _ in 0..<100 where delegate.window == nil {
        try? await Task.sleep(for: .milliseconds(50))
      }
      precondition(delegate.window != nil, "App did not finish launching")
      await runChecks(app, delegate)
      fatalError("⌘Q did not terminate the test app")
    }
    app.run()
  }

  static func runChecks(_ app: NSApplication, _ delegate: AppDelegate) async {
    let window = delegate.window!
    let bar = delegate.bar!
    let button = bar.item.button!

    func check(_ label: String, dock: Bool, minimized: Bool = false, panel: Bool = false) async {
      try? await Task.sleep(for: .milliseconds(550))
      let policy: NSApplication.ActivationPolicy = dock ? .regular : .accessory
      print(
        label, "policy", app.activationPolicy().rawValue, "visible", window.isVisible,
        "minimized", window.isMiniaturized, "panel", bar.panel.isVisible,
        "key", window.isKeyWindow, "active", app.isActive)
      fflush(stdout)
      precondition(app.activationPolicy() == policy)
      precondition(NSRunningApplication.current.activationPolicy == policy)
      precondition(window.isMiniaturized == minimized)
      if !minimized { precondition(window.isVisible == dock) }
      precondition(bar.item.isVisible && bar.panel.isVisible == panel)
      if dock && !minimized { precondition(window.isKeyWindow) }
      if panel { precondition(bar.panel.isKeyWindow) }
    }
    func command(_ key: String, code: UInt16) {
      let event = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: .command,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: app.keyWindow!.windowNumber,
        context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false,
        keyCode: code)!
      app.sendEvent(event)
    }
    func openSettings() async {
      button.performClick(nil)
      await check("Menu only", dock: false, panel: true)
      let host = bar.panel.contentViewController as! NSHostingController<QuickPanel>
      host.rootView.action(.page(.settings))
      await check("Settings", dock: true)
      precondition(delegate.model.page == .settings)
    }
    if CommandLine.arguments.contains("--menu-only") {
      await check("Background launch", dock: false)
      await openSettings()
    } else {
      await check("Normal launch", dock: true)
    }
    let original = delegate.model.language
    delegate.model.language = .chinese
    precondition(app.mainMenu?.items[1].submenu?.title == "编辑")
    precondition(button.toolTip == "XRoute · 分流未开启")
    delegate.model.language = .english
    precondition(app.mainMenu?.items[1].submenu?.title == "Edit")
    precondition(button.toolTip == "XRoute · Routing off")
    delegate.model.language = original
    let page = delegate.model.page
    let previousTheme = delegate.model.theme
    let targetTheme: AppTheme = previousTheme == .matrix ? .neon : .matrix
    for click in 1...7 {
      for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(
          with: type, location: NSPoint(x: 144, y: 35), modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, eventNumber: click, clickCount: click, pressure: 1)!
        app.postEvent(event, atStart: false)
      }
      try? await Task.sleep(for: .milliseconds(90))
      precondition(delegate.model.panel == nil)
      precondition(delegate.model.theme == (click == 7 ? targetTheme : previousTheme))
    }
    delegate.model.theme = previousTheme
    for click in 1...5 {
      for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(
          with: type, location: NSPoint(x: 45, y: window.frame.height - 67), modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, eventNumber: click, clickCount: click, pressure: 1)!
        app.postEvent(event, atStart: false)
      }
      try? await Task.sleep(for: .milliseconds(90))
      precondition(delegate.model.showingUniverse == (click == 5), "Logo click \(click)")
    }
    await check("Universe", dock: true)
    let defaults = UserDefaults.standard
    let initial = defaults.string(forKey: "universePlanet").flatMap(Planet.init) ?? .earth
    let content = window.contentView!
    let center = NSPoint(x: content.frame.midX, y: content.frame.midY)
    let receiver = content.hitTest(center)!
    let scroll = CGEvent(
      scrollWheelEvent2Source: nil, units: .line, wheelCount: 1,
      wheel1: -1, wheel2: 0, wheel3: 0)!
    receiver.scrollWheel(with: NSEvent(cgEvent: scroll)!)
    try? await Task.sleep(for: .milliseconds(100))
    precondition(
      defaults.string(forKey: "universePlanet") == initial.shifted(1).rawValue,
      "Planet scroll failed at \(receiver)")
    precondition(Planet.blackHole.shifted(1) == .earth && Planet.earth.shifted(-1) == .blackHole)
    app.sendEvent(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
        isARepeat: false, keyCode: 53)!)
    await check("Escape", dock: true)
    precondition(!delegate.model.showingUniverse && delegate.model.page == page)
    command("m", code: 46)
    await check("⌘M", dock: true, minimized: true)
    func openUniverse() async {
      let original = delegate.model.page
      bar.toggle(using: .option)
      try? await Task.sleep(for: .milliseconds(250))
      precondition(bar.showingAdvanced)
      let host = bar.panel.contentViewController as! NSHostingController<QuickPanel>
      host.rootView.action(.universe)
      await check("Universe from advanced menu", dock: true)
      precondition(delegate.model.showingUniverse && delegate.model.page == original)
    }
    await openUniverse()
    command("w", code: 13)
    await check("⌘W", dock: false)
    precondition(!delegate.model.showingUniverse)
    await openUniverse()
    command("w", code: 13)
    await check("Close Universe", dock: false)
    await openSettings()
    window.standardWindowButton(.closeButton)!.performClick(nil)
    await check("Close button", dock: false)
    _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false)
    await check("Reopen", dock: true)
    command("w", code: 13)
    await check("Close again", dock: false)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = NSEvent.mouseEvent(
        with: type,
        location: button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil),
        modifierFlags: .option, timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: button.window!.windowNumber, context: nil, eventNumber: 6, clickCount: 1,
        pressure: 1)!
      app.postEvent(event, atStart: false)
    }
    await check("Quit from menu", dock: false, panel: true)
    precondition(bar.showingAdvanced)
    print("PASS • Dock and menu bar lifecycle, sending ⌘Q")
    command("q", code: 12)
    try? await Task.sleep(for: .seconds(1))
  }
}
