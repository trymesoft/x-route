import AppKit
import SwiftUI

#if !DOCK_TEST
@main
#endif
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  let model = Model()
  var window: NSWindow!
  private(set) var bar: MenuBarController!
  private var exiting = false
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.appearance = delegate.model.theme.appearance
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    installMenus()
    model.languageChanged = { [weak self] in
      self?.installMenus()
      self?.bar.update()
    }
    setupWindow()
  }
  private func installMenus() {
    let main = NSMenu()
    let app = NSMenu()
    app.addItem(
      withTitle: L("About XRoute"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
      keyEquivalent: "")
    app.addItem(.separator())
    app.addItem(
      withTitle: L("Hide XRoute"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    app.addItem(
      withTitle: L("Quit XRoute"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = app
    let edit = NSMenu(title: L("Edit"))
    for (title, action, key) in [
      (L("Undo"), "undo:", "z"), (L("Redo"), "redo:", "Z"), (L("Cut"), "cut:", "x"), (L("Copy"), "copy:", "c"),
      (L("Paste"), "paste:", "v"), (L("Select All"), "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
    let view = NSMenu(title: L("Window"))
    view.addItem(withTitle: L("Show Main Window"), action: #selector(openWindow), keyEquivalent: "1").target =
      self
    view.addItem(
      withTitle: L("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    view.addItem(
      withTitle: L("Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = view
    NSApp.mainMenu = main
  }
  private func setupWindow() {
    let root = NSHostingView(rootView: Root(m: model))
    let frame = NSRect(x: 0, y: 0, width: 1000, height: 725)
    window = NSWindow(
      contentRect: frame,
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.title = "XRoute"
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.isMovableByWindowBackground = true
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.contentView = root
    window.setContentSize(frame.size)
    window.center()
    bar = MenuBarController(model: model) { [weak self] page in
      guard let self else { return }
      if model.panel == nil { model.page = page }
      openWindow()
    }
    model.notify = { [weak self] in self?.updateMenu() }
    updateMenu()
    let login =
      NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(
        forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    if !login && !CommandLine.arguments.contains("--menu-only") { openWindow() }
    if CommandLine.arguments.contains("--start"), model.error == nil {
      do {
        _ = try Plan(model.config, model.snapshot)
        model.start()
      } catch { model.error = error.localizedDescription }
    }
    Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self else { return }
        self.model.poll(advanced: self.bar.showingAdvanced)
      }
    }
  }
  func updateMenu() {
    bar.update()
    if model.error != nil { openWindow() }
    if exiting && !model.locked {
      exiting = false
      NSApp.reply(toApplicationShouldTerminate: model.error == nil)
    }
  }
  @objc func openWindow() {
    bar?.dismiss()
    model.showingUniverse = false
    // LSUIElement keeps login launches out of the Dock until the main window opens.
    if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func windowWillClose(_ notification: Notification) {
    guard notification.object as? NSWindow === window else { return }
    model.showingUniverse = false
    NSApp.setActivationPolicy(.accessory)
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    openWindow()
    return true
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if model.phase.active || model.phase == .stopping {
      exiting = true
      model.stop()
      return .terminateLater
    }
    if model.locked { model.stop() }
    return .terminateNow
  }
}
