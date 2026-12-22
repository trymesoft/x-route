import AppKit
import SwiftUI

// Exercise an actual status button and panel without starting a network session.
@main @MainActor struct MenuSmoke {
  static func main() throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.appearance = NSAppearance(named: .aqua)
    let m = Model()
    var selected: Page?
    let controller = MenuBarController(model: m) { selected = $0 }
    func settle() { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.12)) }
    settle()
    let status = controller.item
    let panel = controller.panel
    let button = status.button!
    for _ in 0..<25 where button.window?.screen == nil { settle() }
    let view = panel.contentViewController!.view
    let host = panel.contentViewController as! NSHostingController<QuickPanel>
    print("Status frame", button.window!.frame, "shown", button.window!.isVisible)
    precondition(status.isVisible && button.window!.isVisible)
    let crossed = Phase.running.menuImage().tiffRepresentation!
    let moving = Phase.lanOnly.menuImage(from: .running, progress: 0.35).tiffRepresentation!
    let parallel = Phase.lanOnly.menuImage().tiffRepresentation!
    precondition(moving != crossed && moving != parallel && crossed != parallel)
    precondition(Phase.running.menuImage(from: .lanOnly, progress: 1).tiffRepresentation == crossed)
    let size = NSSize(width: 318, height: 370)
    for screen in NSScreen.screens {
      let visible = screen.visibleFrame
      for center in [visible.minX + 3, visible.midX, visible.maxX - 3] {
        let origin = MenuBarController.panelOrigin(
          size: size, center: center, visible: visible, menuBottom: screen.frame.maxY - 30)
        let frame = NSRect(origin: origin, size: size)
        precondition(visible.contains(frame))
        precondition(frame.maxY == min(visible.maxY, screen.frame.maxY - 30))
      }
      print("Checked display", screen.frame, "visible", visible)
    }
    func checkPosition() {
      let screen = button.window!.screen!
      let actual = view.window!.frame
      let gap = min(screen.visibleFrame.maxY, button.window!.frame.minY) - actual.maxY
      print("Panel", actual, "gap", gap, "key", panel.isKeyWindow, "active", app.isActive)
      guard gap == 0, actual.size == view.bounds.size, screen.visibleFrame.contains(actual)
      else { exit(5) }
    }
    for phase in [Phase.idle, .running, .lanOnly, .starting, .stopping] {
      m.phase = phase
      controller.update()
      guard let image = button.image, image.isTemplate, let tiff = image.tiffRepresentation,
        let raster = NSBitmapImageRep(data: tiff)
      else { fatalError("Missing icon") }
      var pixels = 0
      for x in 0..<raster.pixelsWide {
        for y in 0..<raster.pixelsHigh where (raster.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.3
        {
          pixels += 1
        }
      }
      precondition(pixels > 24)
      if !panel.isVisible { button.performClick(nil) }
      settle()
      guard panel.isVisible, view.bounds.height > 300 else {
        print("Panel closed during idle check", phase, view.bounds)
        exit(12)
      }
      checkPosition()
      print(phase, "opaque", pixels, "panel", view.bounds)
      if phase == .running || phase == .lanOnly || phase == .idle {
        let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: bitmap)
        precondition(bitmap.colorAt(x: 0, y: 0)!.alphaComponent < 0.1)
        for x in [bitmap.pixelsWide / 4, bitmap.pixelsWide / 2, 3 * bitmap.pixelsWide / 4] {
          precondition(bitmap.colorAt(x: x, y: 1)!.alphaComponent > 0.9)
        }
        try bitmap.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: ".build/menu-\(phase).png"))
      }
    }
    for mode in [NSAppearance.Name.darkAqua, .aqua, .darkAqua] {
      app.appearance = NSAppearance(named: mode)
      settle()
      guard panel.isVisible else { exit(17) }
      let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
      view.cacheDisplay(in: view.bounds, to: rep)
      let level = rep.colorAt(x: 10, y: 10)!.usingColorSpace(.sRGB)!.brightnessComponent
      print("Open panel", mode.rawValue, view.effectiveAppearance.name.rawValue, level)
      guard mode == .aqua ? level > 0.85 : level < 0.35 else { exit(18) }
    }
    app.appearance = nil
    host.rootView.action(.page(.rules))
    settle()
    print("navigation", selected as Any, "open", panel.isVisible)
    guard selected == .rules && !panel.isVisible else { exit(3) }
    let standardHeight = view.bounds.height
    controller.toggle(using: .option)
    settle()
    checkPosition()
    precondition(controller.showingAdvanced && view.bounds.height > standardHeight + 120)
    controller.dismiss()
    m.phase = .idle
    button.performClick(nil)
    settle()
    precondition(panel.isVisible)
    precondition(!controller.showingAdvanced && view.bounds.height == standardHeight)
    checkPosition()
    button.performClick(nil)
    settle()
    guard !panel.isVisible else { exit(4) }
    // Dispatch test events only inside this test process.
    let other = NSWindow(
      contentRect: NSRect(x: 60, y: 60, width: 100, height: 60),
      styleMask: .borderless, backing: .buffered, defer: false)
    let target = ClickTarget(frame: other.contentView!.bounds)
    other.contentView = target
    other.alphaValue = 0
    other.orderFrontRegardless()
    func mouse(_ type: NSEvent.EventType, in window: NSWindow) {
      let e = NSEvent.mouseEvent(
        with: type, location: NSPoint(x: 12, y: 12), modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
      app.sendEvent(e)
    }
    for type in [NSEvent.EventType.leftMouseDown, .rightMouseDown, .otherMouseDown] {
      button.performClick(nil)
      settle()
      guard panel.isVisible else { exit(6) }
      mouse(type, in: other)
      settle()
      print("Outside click", type.rawValue, "open", panel.isVisible, "clicks received", target.clicks)
      if panel.isVisible { exit(7) }
    }
    guard target.clicks == 3 else { exit(13) }
    other.orderOut(nil)
    button.performClick(nil)
    settle()
    guard panel.isVisible else { exit(8) }
    mouse(.otherMouseDown, in: view.window!)
    settle()
    guard panel.isVisible else { exit(14) }
    let esc = NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: [],
      timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: view.window!.windowNumber, context: nil, characters: "\u{1b}",
      charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!
    app.sendEvent(esc)
    settle()
    guard !panel.isVisible else { exit(9) }
    button.performClick(nil)
    settle()
    guard panel.isVisible else { exit(10) }
    NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: app)
    settle()
    guard !panel.isVisible else { exit(11) }
    button.performClick(nil)
    settle()
    guard panel.isVisible else { exit(15) }
    NSWorkspace.shared.notificationCenter.post(
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    settle()
    guard !panel.isVisible else { exit(16) }

    let probe = QuitProbe()
    app.delegate = probe
    app.deactivate()
    settle()
    guard !app.isActive else { exit(22) }
    button.performClick(nil)
    guard panel.isVisible, panel.isKeyWindow else { exit(19) }
    func sendQ(_ flags: NSEvent.ModifierFlags) {
      app.sendEvent(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
        context: nil, characters: "q", charactersIgnoringModifiers: "q",
        isARepeat: false, keyCode: 12)!)
    }
    sendQ([.command, .option])
    guard panel.isVisible, probe.requests == 0 else { exit(20) }
    sendQ(.command)
    settle()
    guard !panel.isVisible, probe.requests == 1 else { exit(21) }
    print(
      "PASS • icon animation, position, Option panel, navigation, clicks, Escape, app and space changes, ⌘Q")
  }
}

@MainActor private final class QuitProbe: NSObject, NSApplicationDelegate {
  var requests = 0
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    requests += 1
    return .terminateCancel
  }
}

@MainActor private final class ClickTarget: NSView {
  var clicks = 0
  override func mouseDown(with event: NSEvent) { clicks += 1 }
  override func rightMouseDown(with event: NSEvent) { clicks += 1 }
  override func otherMouseDown(with event: NSEvent) { clicks += 1 }
}
