import AppKit
import ServiceManagement
import SwiftUI

extension Phase {
  var shortcut: String {
    switch self {
    case .idle: L("Start Routing")
    case .running, .lanOnly: L("Stop Routing")
    case .starting: L("Cancel Start")
    case .stopping: L("Restoring")
    }
  }

  func summary(_ routes: String) -> String {
    switch self {
    case .idle: L("macOS selects the interface")
    case .running, .lanOnly: routes
    case .starting: L("Requesting access and setting up routes")
    case .stopping: L("Removing temporary network settings")
    }
  }

  // Draw the brand mark directly. A missing system symbol must never leave a blank button.
  @MainActor func menuImage(from: Phase? = nil, progress: CGFloat = 1) -> NSImage {
    let t = progress * progress * (3 - 2 * progress)
    let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
      NSColor.black.set()
      for top in [false, true] {
        let start: CGFloat = top ? 14 : 4
        let initial = (from ?? self) == .lanOnly ? start : 18 - start
        let target = self == .lanOnly ? start : 18 - start
        let end = initial + (target - initial) * t
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 2, y: start))
        path.curve(
          to: NSPoint(x: 16.5, y: end), controlPoint1: NSPoint(x: 9.5, y: start),
          controlPoint2: NSPoint(x: 10, y: end))
        path.lineWidth = 2.3
        path.lineCapStyle = .round
        path.stroke()
        let node = NSBezierPath(ovalIn: NSRect(x: 14.2, y: end - 2.4, width: 4.8, height: 4.8))
        node.fill()
        if !self.active {
          NSRect(x: 15.5, y: end - 1.1, width: 2.2, height: 2.2).fill(using: .clear)
        }
        if progress < 1 && (from != self || top) {
          // Follow the same cubic as the stroke, with a gap visible in either menu bar theme.
          let u = 1 - progress
          let x =
            2 * u * u * u + 3 * 9.5 * u * u * progress + 3 * 10 * u * progress * progress + 16.5
            * progress * progress * progress
          let y = start + (end - start) * t
          let r = 2.2 * min(1, 6 * min(progress, u))
          let dot = NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
          NSGraphicsContext.saveGraphicsState()
          NSGraphicsContext.current?.compositingOperation = .clear
          NSBezierPath(ovalIn: dot.insetBy(dx: -0.8, dy: -0.8)).fill()
          NSGraphicsContext.restoreGraphicsState()
          NSBezierPath(ovalIn: dot).fill()
        }
      }
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "XRoute · " + title
    return image
  }
}

// Let the menu take keyboard focus without bringing the main window forward.
private final class StatusPanel: NSPanel {
  override var canBecomeKey: Bool { true }
}

@MainActor final class MenuBarController: NSObject, NSWindowDelegate {
  private let model: Model
  private let navigate: (Page) -> Void
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let panel: NSPanel = StatusPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
    backing: .buffered, defer: false)
  private var localMonitor: Any?
  private var outsideMonitor: Any?
  private var anchor: (screen: NSScreen, x: CGFloat)?
  private var iconPhase: Phase?
  private var animation: Task<Void, Never>?
  private var hover: Task<Void, Never>?
  private var lastHover = -TimeInterval.infinity
  private var host: NSHostingController<QuickPanel>!
  var showingAdvanced: Bool { panel.isVisible && host.rootView.advanced }

  init(model: Model, navigate: @escaping (Page) -> Void) {
    self.model = model
    self.navigate = navigate
    super.init()
    let name = "XRoute"
    // Give the item a first-run position away from the notch. Command-drag persists a user's choice.
    UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position " + name: 235])
    item.autosaveName = name
    item.isVisible = true
    item.button?.target = self
    item.button?.action = #selector(togglePanel)
    item.button?.setAccessibilityLabel("XRoute")
    item.button?.addTrackingArea(
      NSTrackingArea(
        rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
        owner: self, userInfo: nil))
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.hidesOnDeactivate = false
    panel.animationBehavior = .none
    host = NSHostingController(
      rootView: QuickPanel(m: model, action: { [weak self] in self?.perform($0) }))
    panel.contentViewController = host
    panel.delegate = self
    update()
  }

  func update() {
    let phase = model.phase
    item.button?.toolTip = "XRoute · " + phase.title
    item.button?.setAccessibilityValue(phase.title)
    guard iconPhase != phase else {
      item.button?.image?.accessibilityDescription = "XRoute · " + phase.title
      return
    }
    animation?.cancel()
    animation = nil
    if let old = iconPhase, phase.active {
      animate(from: old, to: phase)
    } else {
      item.button?.image = phase.menuImage()
    }
    iconPhase = phase
  }

  @objc func mouseEntered(with event: NSEvent) {
    let now = ProcessInfo.processInfo.systemUptime
    guard now - lastHover > 5, animation == nil, !panel.isVisible else { return }
    hover?.cancel()
    hover = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(280))
      guard !Task.isCancelled, let self, animation == nil, !panel.isVisible else { return }
      lastHover = now
      animate(from: model.phase, to: model.phase)
    }
  }

  @objc func mouseExited(with event: NSEvent) { hover?.cancel() }

  private func animate(from old: Phase, to phase: Phase) {
    guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
      item.button?.image = phase.menuImage()
      return
    }
    animation = Task { [weak self] in
      for frame in 1...22 {
        guard !Task.isCancelled else { return }
        self?.item.button?.image = phase.menuImage(from: old, progress: CGFloat(frame) / 22)
        try? await Task.sleep(for: .milliseconds(32))
      }
      if !Task.isCancelled { self?.animation = nil }
    }
  }

  @objc func togglePanel() {
    toggle(using: NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags)
  }

  func toggle(using modifiers: NSEvent.ModifierFlags) {
    guard let button = item.button else { return }
    if panel.isVisible {
      dismiss()
      return
    }
    let advanced = modifiers.contains(.option)
    model.refresh()
    model.poll(advanced: advanced)
    if host.rootView.advanced != advanced { host.rootView.advanced = advanced }
    guard let bar = button.window, let screen = bar.screen else { return }
    anchor = (screen, bar.frame.midX)
    // The status item can be mirrored on multiple displays. Its window may still
    // refer to the other display when the mouse event arrives.
    if let event = NSApp.currentEvent, [.leftMouseUp, .leftMouseDown].contains(event.type) {
      let point = NSEvent.mouseLocation
      if let clicked = NSScreen.screens.first(where: { $0.frame.contains(point) }),
        clicked != screen,
        clicked.frame.maxY - point.y <= max(bar.frame.height, NSStatusBar.system.thickness) + 2
      {
        anchor = (clicked, point.x)
      }
    }
    if let view = panel.contentView { panel.setContentSize(view.fittingSize) }
    positionPanel()
    panel.makeKeyAndOrderFront(nil)
    watchForDismissal()
    button.highlight(true)
  }

  static func panelOrigin(size: NSSize, center: CGFloat, visible: NSRect, menuBottom: CGFloat)
    -> NSPoint
  {
    let margin: CGFloat = 8
    let rightmost = visible.maxX - margin - size.width
    let x = max(visible.minX + margin, min((center - size.width / 2).rounded(), rightmost))
    let top = min(visible.maxY, menuBottom)
    return NSPoint(x: x, y: top - size.height)
  }

  private func positionPanel() {
    guard let anchor, let bar = item.button?.window else { return }
    let screen = anchor.screen
    let menuBottom =
      bar.screen == screen ? bar.frame.minY : screen.frame.maxY - NSStatusBar.system.thickness
    let origin = Self.panelOrigin(
      size: panel.frame.size, center: anchor.x, visible: screen.visibleFrame,
      menuBottom: menuBottom)
    if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
  }

  // A menu-bar app can stay inactive while its panel is visible. In that case
  // losing focus alone cannot tell us when the user clicked another app.
  private func watchForDismissal() {
    guard localMonitor == nil && outsideMonitor == nil else { return }
    let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
      self?.dismiss()
    }
    localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown)) {
      [weak self] event in
      guard let self, panel.isVisible else { return event }
      if event.type == .keyDown {
        guard panel.isKeyWindow else { return event }
        if event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command,
          event.charactersIgnoringModifiers?.lowercased() == "q"
        {
          perform(.quit)
          return nil
        }
        if event.keyCode == 53 {
          dismiss()
          return nil
        }
        return event
      }
      if let window = event.window {
        if window === panel { return event }
        // The status button's mouse-up action already toggles the panel.
        if window === item.button?.window && event.type == .leftMouseDown { return event }
      }
      dismiss()
      return event
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(contextChanged),
      name: NSApplication.didResignActiveNotification, object: NSApp)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(contextChanged),
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
  }

  @objc private func contextChanged(_ notification: Notification) { dismiss() }

  private func stopWatching() {
    if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
    localMonitor = nil
    outsideMonitor = nil
    NotificationCenter.default.removeObserver(
      self, name: NSApplication.didResignActiveNotification, object: NSApp)
    NSWorkspace.shared.notificationCenter.removeObserver(
      self, name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
  }

  func windowDidResize(_ notification: Notification) { positionPanel() }

  func dismiss() {
    stopWatching()
    anchor = nil
    panel.orderOut(nil)
    item.button?.highlight(false)
  }

  private func perform(_ action: QuickPanel.Action) {
    dismiss()
    switch action {
    case .toggle:
      if model.locked {
        model.stop()
        return
      }
      guard model.panel == nil, model.error == nil else {
        navigate(model.page)
        return
      }
      model.refresh()
      do {
        _ = try Plan(model.config, model.snapshot)
        model.start()
      } catch {
        model.error = error.localizedDescription
        navigate(.overview)
      }
    case .page(let page): navigate(page)
    case .universe:
      navigate(model.page)
      model.openUniverse()
    case .quit: NSApp.terminate(nil)
    }
  }
}

struct QuickPanel: View {
  enum Action {
    case toggle
    case page(Page)
    case universe
    case quit
  }
  @ObservedObject var m: Model
  var advanced = false
  let action: (Action) -> Void
  @State private var login = SMAppService.mainApp.status
  @State private var loginError = ""
  private var stateColor: Color {
    switch m.phase {
    case .running: m.theme.secondary
    case .lanOnly: .warning
    case .idle: m.theme.muted
    default: m.theme.highlight
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Mark()
        VStack(alignment: .leading, spacing: 3) {
          Text("XRoute").font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(
            m.theme.ink)
          Text(m.phase.title).type(12, .semibold, stateColor)
        }
        Spacer()
        Button {
          action(.toggle)
        } label: {
          HStack(spacing: 4) {
            Image(systemName: "power")
            Text(m.phase.shortcut)
          }
          .type(12, .semibold, m.phase.active ? m.theme.ink : .white)
          .padding(.horizontal, 11).frame(height: 31)
          .background(
            m.phase.active ? m.theme.subtleButton : m.theme.fill,
            in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain).disabled(m.phase == .stopping)
      }.padding(.horizontal, 17).padding(.top, 17).padding(.bottom, 14)
      VStack(alignment: .leading, spacing: 12) {
        if advanced || m.phase != .running {
          Text(m.phase.summary(m.routeSummary)).type(12, .medium, m.theme.muted)
        }
        if advanced {
          details(m.wan, isWAN: true)
          m.theme.line.frame(height: 1)
          details(m.lan, isWAN: false)
          m.theme.line.frame(height: 1)
          HStack {
            metric(L("Duration"), m.traffic.duration)
            Spacer()
            metric(L("Total traffic"), m.phase.active ? LinkBytes.format(m.traffic.total) : "—")
            Spacer()
            metric(L("Switches"), m.phase.active ? L("%@", m.traffic.switches) : "—")
          }.help(L("Traffic on both interfaces during this session. Fallback and recovery each count as one switch."))
        } else {
          port(m.wan, isWAN: true)
          port(m.lan, isWAN: false)
        }
      }.padding(14).background(m.theme.canvas, in: RoundedRectangle(cornerRadius: 13))
        .padding(.horizontal, 14).padding(.bottom, 10)
      if advanced {
        Button {
          action(.universe)
        } label: {
          HStack(spacing: 10) {
            Image(systemName: "sparkles").frame(width: 18).type(14, .medium, m.theme.highlight)
            Text(L("Route Universe")).type(13, .medium)
            Spacer()
            Image(systemName: "chevron.right").type(10, .medium, m.theme.muted)
          }
        }.buttonStyle(MenuRowStyle())
          .disabled(m.panel != nil || m.error != nil)
      }
      ForEach([Page.overview, .rules, .inspect, .settings], id: \.self) { page in
        Button {
          action(.page(page))
        } label: {
          HStack(spacing: 10) {
            Image(systemName: page.icon).frame(width: 18).type(14, .medium, m.theme.highlight)
            Text(page == .overview ? L("Open Main Window") : page.title).type(13, .medium)
            Spacer()
            if page == .rules { Text(L("%@ enabled", m.config.active.count)).type(12, .regular, m.theme.muted) }
            Image(systemName: "chevron.right").type(10, .medium, m.theme.muted)
          }
        }.buttonStyle(MenuRowStyle())
      }
      m.theme.line.frame(height: 1).padding(.vertical, 7).padding(.horizontal, 16)
      HStack {
        if login == .requiresApproval {
          Button(L("Allow login in System Settings")) { SMAppService.openSystemSettingsLoginItems() }
            .buttonStyle(.plain).type(12, .medium, m.theme.highlight)
        } else {
          Toggle(L("Launch at Login"), isOn: Binding(get: { login == .enabled }, set: setLogin))
            .toggleStyle(.switch).controlSize(.small).type(12, .medium, m.theme.muted)
            .help(L("Open in the menu bar at login. Start routing manually."))
        }
        Spacer()
        Button {
          action(.quit)
        } label: {
          Label(L("Quit"), systemImage: "power").type(12, .medium, m.theme.muted)
        }.buttonStyle(.plain).help(L("Quit XRoute and restore routes (⌘Q)"))
      }.padding(.horizontal, 18).frame(height: 29).padding(.bottom, 10)
      if !loginError.isEmpty {
        Text(loginError).type(11, .regular, .errorText).padding(.horizontal, 16).padding(
          .bottom, 10)
      }
    }.frame(width: 318).fixedSize(horizontal: false, vertical: true)
      .background(m.theme.surface, in: RoundedRectangle(cornerRadius: 15))
      .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(m.theme.line, lineWidth: 1))
      .tint(m.theme.fill)
      .environment(\.appTheme, m.theme)
      .environment(\.locale, Locale(identifier: AppLanguage.current.rawValue))
      .onAppear { login = SMAppService.mainApp.status }
  }

  private func metric(_ title: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).type(11, .medium, m.theme.muted)
      Text(value).mono(12)
    }
  }

  private func details(_ p: Port, isWAN: Bool) -> some View {
    let speed = p.ready ? m.traffic.rates[p.id] : nil
    let dns = (isWAN ? p.dns : m.servers).joined(separator: "  ")
    return VStack(spacing: 6) {
      port(p, isWAN: isWAN)
      HStack {
        Text("↓ " + (speed.map { LinkBytes.format($0.down) + "/s" } ?? "—")).mono(12, m.theme.secondary)
        Spacer()
        Text("↑ " + (speed.map { LinkBytes.format($0.up) + "/s" } ?? "—")).mono(12, m.theme.highlight)
      }.help(L("Receive and send rates"))
      HStack {
        Text(L("Gateway")).type(11, .medium, m.theme.muted)
        Spacer()
        Text(p.gateway.isEmpty ? "—" : p.gateway).mono(11)
      }
      HStack(alignment: .top) {
        Text(!isWAN && !m.config.customDNS.isEmpty ? L("Custom DNS") : "DNS").type(11, .medium, m.theme.muted)
        Spacer()
        Text(dns.isEmpty ? "—" : dns).mono(11).lineLimit(2).multilineTextAlignment(.trailing)
          .help(dns)
      }
    }
  }

  private func port(_ p: Port, isWAN: Bool) -> some View {
    HStack(spacing: 8) {
      Image(systemName: p.medium.icon).frame(width: 20)
        .type(14, .semibold, p.ready ? (isWAN ? m.theme.highlight : m.theme.secondary) : m.theme.muted)
      Text((isWAN ? L("WAN ") : L("LAN ")) + p.medium.title).type(13, .medium).lineLimit(1)
      Text(p.id).mono(11, m.theme.muted)
      Spacer()
      Text(p.ready ? p.ip : L("Disconnected")).mono(12, p.ready ? m.theme.ink : m.theme.muted)
    }
  }
  private func setLogin(_ on: Bool) {
    loginError = ""
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    } catch { loginError = L("Check Login Items in System Settings.\n") + error.localizedDescription }
    login = SMAppService.mainApp.status
  }
}

private struct MenuRowStyle: ButtonStyle {
  @Environment(\.appTheme) private var theme
  @State private var hovered = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.padding(.horizontal, 10).frame(height: 35)
      .background(
        theme.highlight.opacity(configuration.isPressed ? 0.15 : (hovered ? 0.07 : 0)),
        in: RoundedRectangle(cornerRadius: 8)
      )
      .contentShape(Rectangle()).onHover { hovered = $0 }.padding(.horizontal, 8)
  }
}
