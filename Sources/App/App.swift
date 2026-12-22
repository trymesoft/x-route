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
    let main = NSMenu()
    let app = NSMenu()
    app.addItem(
      withTitle: "关于 XRoute", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
      keyEquivalent: "")
    app.addItem(.separator())
    app.addItem(
      withTitle: "隐藏 XRoute", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    app.addItem(
      withTitle: "退出 XRoute", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = app
    let edit = NSMenu(title: "编辑")
    for (title, action, key) in [
      ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"), ("拷贝", "copy:", "c"),
      ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
    let view = NSMenu(title: "窗口")
    view.addItem(withTitle: "显示主窗口", action: #selector(openWindow), keyEquivalent: "1").target =
      self
    view.addItem(
      withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    view.addItem(
      withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = view
    NSApp.mainMenu = main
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
