import SwiftUI

struct Rules: View {
  @ObservedObject var m: Model
  @State private var search = ""
  @State private var deleting: Rule?
  @State private var hovered: Rule.ID?
  var filtered: [Rule] {
    m.config.rules.filter {
      search.isEmpty || $0.value.localizedCaseInsensitiveContains(search)
        || $0.kind.title.localizedCaseInsensitiveContains(search)
    }
  }
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").foregroundStyle(m.theme.muted)
      TextField(L("Search networks, IP addresses or domains"), text: $search).textFieldStyle(.plain)
      if !search.isEmpty {
        Button {
          search = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
        }.buttonStyle(.plain)
      }
    }.card(12)
    Text(m.locked ? L("Stop routing before editing rules.") : L("Enabled targets use the LAN. Add each domain separately. A domain can resolve to multiple IPv4 addresses.")).type(
      13, .regular, m.theme.muted)
    VStack(spacing: 0) {
      HStack {
        Text(L("LAN destination"))
        Spacer()
        Text(L("Type")).frame(width: 90)
        Text(L("Enabled")).frame(width: 70)
        Text(L("Actions")).frame(width: 80)
      }.type(12, .medium, m.theme.muted).padding(.bottom, 13)
      m.theme.line.frame(height: 1)
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(filtered) { r in
            HStack {
              Tile(icon: r.kind.symbol, color: r.enabled ? m.theme.highlight : m.theme.muted, size: 32)
              Text(r.value).mono(14, r.enabled ? m.theme.ink : m.theme.muted).lineLimit(1).help(r.value)
              Spacer()
              Text(r.kind.title).type(13, .regular, m.theme.muted).frame(width: 90)
              Toggle(
                "",
                isOn: Binding(
                  get: { r.enabled },
                  set: { on in
                    var cfg = m.config
                    if let i = cfg.rules.firstIndex(where: { $0.id == r.id }) {
                      cfg.rules[i].enabled = on
                      m.save(cfg)
                    }
                  })
              ).labelsHidden().toggleStyle(.switch).controlSize(.small)
                .accessibilityLabel(L("Enable rule ") + r.value).frame(width: 70)
              HStack(spacing: 16) {
                Button {
                  m.panel = .edit(r)
                } label: {
                  Image(systemName: "pencil")
                }.help(L("Edit rule"))
                Button {
                  deleting = r
                } label: {
                  Image(systemName: "trash")
                }.help(L("Delete rule"))
              }.buttonStyle(.plain).type(15, .medium, hovered == r.id ? m.theme.highlight : m.theme.muted).frame(width: 80)
            }.frame(height: 56).contentShape(Rectangle())
              .onHover { inside in
                if inside { hovered = r.id } else if hovered == r.id { hovered = nil }
              }
            m.theme.line.frame(height: 1)
          }
          if filtered.isEmpty {
            Text(search.isEmpty ? L("Click Add Rule to create your first rule.") : L("No matching rules.")).type(14, .regular, m.theme.muted).padding(
              50)
          }
        }
      }.disabled(m.locked)
      HStack {
        Text(L("Rules: %@   Enabled: %@", m.config.rules.count, m.config.active.count))
        Spacer()
        Text(L("Saved locally"))
      }.type(12, .regular, m.theme.muted)
    }.card()
      .alert(
        L("Delete this rule?"),
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { r in
        Button(L("Cancel"), role: .cancel) {}
        Button(L("Delete"), role: .destructive) {
          var cfg = m.config
          cfg.rules.removeAll { $0.id == r.id }
          m.save(cfg)
        }
      } message: { r in
        Text(r.value)
      }
  }
}

struct Editor: View {
  @ObservedObject var m: Model
  let rule: Rule?
  @State private var input: String
  @State private var enabled: Bool
  init(m: Model, rule: Rule?) {
    self.m = m
    self.rule = rule
    _input = State(initialValue: rule?.value ?? "")
    _enabled = State(initialValue: rule?.enabled ?? true)
  }
  var value: String? { try? Rule.normalize(input) }
  var invalid: String? {
    do {
      let v = try Rule.normalize(input)
      if m.config.rules.contains(where: { $0.value == v && $0.id != rule?.id }) { return L("This rule already exists.") }
      if m.config.rules.count >= 512 && rule == nil { return L("You can add up to 512 rules.") }
      return nil
    } catch { return error.localizedDescription }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text(rule == nil ? L("Add LAN Rule") : L("Edit LAN Rule")).type(20, .bold)
      Text(L("Enter a subnet, IP address or fully qualified domain name")).type(13, .medium, m.theme.muted)
      TextField(L("e.g. git.corp.example"), text: $input).field()
      if input.isEmpty {
        Text("10.20.0.0/16   ·   10.20.1.8   ·   git.corp.example").mono(12, m.theme.muted)
      } else if let invalid {
        Text(invalid).type(12, .regular, .errorText)
      } else if let v = value {
        Text(L("%@   ·   %@   →   LAN %@", Rule(value:v).kind.title, v, m.lan.id)).type(13, .medium, m.theme.secondary)
          .lineLimit(2)
      }
      Toggle(L("Enable this rule"), isOn: $enabled).toggleStyle(.switch).controlSize(.small)
      HStack {
        Spacer()
        Button(L("Cancel")) { m.panel = nil }.keyboardShortcut(.cancelAction)
        Button(L("Save Rule")) {
          guard let v = value else { return }
          var cfg = m.config
          var r = rule ?? Rule(value: v)
          r.value = v
          r.enabled = enabled
          if let i = cfg.rules.firstIndex(where: { $0.id == r.id }) {
            cfg.rules[i] = r
          } else {
            cfg.rules.insert(r, at: 0)
          }
          m.panel = nil
          m.save(cfg)
        }.keyboardShortcut(.defaultAction).disabled(invalid != nil)
      }
    }.padding(26).frame(width: 455).background(m.theme.surface)
      .tint(m.theme.fill).environment(\.appTheme, m.theme)
  }
}

struct Inspect: View {
  @ObservedObject var m: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L("Check the active interface")).type(16, .semibold)
      Text(L("Reads local IPv4 routes. Domain lookups send DNS queries without visiting the site.")).type(13, .regular, m.theme.muted)
      HStack {
        TextField(L("Enter an IP address or domain"), text: $m.query).field().onSubmit { m.check() }
          .onChange(of: m.query) { _, _ in
            m.results = []
            m.checkError = ""
          }
        Button(m.checking ? L("Checking…") : L("Check Route")) { m.check() }.buttonStyle(ActionStyle()).disabled(
          m.checking)
      }
      HStack {
        Text(L("Examples")).type(12, .regular, m.theme.muted)
        ForEach(
          Array(Set(["1.1.1.1"] + Array(m.servers.prefix(1)) + m.config.domains.prefix(1)))
            .sorted(), id: \.self
        ) { s in
          Button {
            m.query = s
          } label: {
            Badge(text: s, color: m.theme.highlight)
          }.buttonStyle(.plain).lineLimit(1)
        }
      }
    }.card()
    if !m.checkError.isEmpty { Text(m.checkError).type(13, .regular, .errorText) }
    if m.results.isEmpty {
      VStack(spacing: 16) {
        if m.checking {
          ProgressView().controlSize(.small)
          Text(L("Reading routes…")).type(14, .medium, m.theme.muted)
        } else {
          HStack(spacing: 12) {
            Image(systemName: "globe")
            Image(systemName: "arrow.right").foregroundStyle(m.theme.muted)
            Image(systemName: "point.3.connected.trianglepath.dotted")
          }.type(22, .medium, m.theme.highlight).accessibilityHidden(true)
          Text(L("Compare current and expected interfaces")).type(15, .semibold)
          Text(L("Enter an IP address or domain and press Return")).type(13, .regular, m.theme.muted)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity).card()
    } else {
      HStack {
        Text(L("Current route and expected interface with routing on")).type(15, .semibold)
        Spacer()
        if let reply = m.routeReply {
          Label(reply, systemImage: "pawprint.fill").type(12, .medium, m.theme.highlight)
        }
      }
      ScrollView {
        ForEach(m.results) { r in
          HStack {
            VStack(alignment: .leading, spacing: 6) {
              Text(r.id).mono(15)
              Text(L("Gateway  ") + (r.gateway.isEmpty ? L("Direct") : r.gateway)).type(12, .regular, m.theme.muted)
            }
            Spacer()
            Image(systemName: "arrow.right").type(14, .medium, m.theme.muted)
            ForEach([true, false], id: \.self) { current in
              let id = current ? r.device : r.expected
              let color = id == m.wan.id ? m.theme.highlight : (id == m.lan.id ? m.theme.secondary : m.theme.ink)
              VStack(alignment: .leading, spacing: 6) {
                Text(current ? L("Current") : L("Expected")).type(12, .regular, m.theme.muted)
                Text(id).mono(14, color)
              }.frame(minWidth: 88)
            }
            Badge(
              text: r.device == r.expected ? L("Match") : L("Mismatch"),
              color: r.device == r.expected ? m.theme.secondary : .warning).fixedSize().frame(minWidth: 84)
          }.card(16).padding(1)
        }
      }
    }
    Text(L("This check shows system routes. A proxy or VPN may change the actual connection.")).type(12, .regular, m.theme.muted)
  }
}

struct Settings: View {
  private let controlWidth: CGFloat = 328
  @ObservedObject var m: Model
  @State private var draft: Config
  @State private var saved = false
  init(m: Model) {
    self.m = m
    _draft = State(initialValue: m.config)
  }
  private func selectionRow<Items: View>(_ title: String, _ label: String, @ViewBuilder items: () -> Items) -> some View {
    HStack {
      Text(title).type(14, .medium)
      Spacer()
      Menu(content: items) {
        HStack(spacing: 8) {
          Text(label).type(13, .medium).lineLimit(1).truncationMode(.middle)
          Spacer(minLength: 0)
          Image(systemName: "chevron.up.chevron.down").type(11, .semibold, m.theme.muted)
        }.padding(.horizontal, 12).frame(width: controlWidth, height: 34)
          .background(m.theme.canvas, in: RoundedRectangle(cornerRadius: 9))
          .overlay(RoundedRectangle(cornerRadius: 9).stroke(m.theme.line))
          .contentShape(Rectangle())
      }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .accessibilityLabel(title).accessibilityValue(label).help(label)
    }
  }
  func picker(_ title: String, _ value: Binding<String>, _ preferred: Medium) -> some View {
    let ports = m.snapshot.ports
    let external = preferred == .wifi
    let id = m.locked ? (external ? m.wan.id : m.lan.id)
      : m.snapshot.automatic(preferred, excluding: external ? draft.lan : draft.wan)
    let detected = id.isEmpty ? L("Not detected") : m.snapshot.port(id).name + "  ·  " + id
    let automatic = L("Automatic  ·  ") + detected
    let selected = ports.first { $0.id == value.wrappedValue }
    let manual = selected.map { $0.name + "  ·  " + $0.id } ?? value.wrappedValue + L(" · Unavailable")
    let label = value.wrappedValue == Config.automatic ? automatic : manual
    return selectionRow(title, label) {
      Picker(title, selection: value) {
        Text(L("Automatic (prefer %@)", preferred.title)).tag(Config.automatic)
        if value.wrappedValue != Config.automatic && selected == nil {
          Text(manual).tag(value.wrappedValue)
        }
        ForEach(ports) { p in
          Label(p.name + "  ·  " + p.id + (p.ready ? "  ·  " + p.ip : ""), systemImage: p.medium.icon)
            .tag(p.id)
        }
      }.pickerStyle(.inline).labelsHidden()
    }
  }
  private var appearance: some View {
    VStack(spacing: 12) {
      selectionRow(L("Language"), m.language.title) {
        Picker(L("Language"), selection: $m.language) {
          ForEach(AppLanguage.allCases, id: \.self) { choice in
            Text(choice.title).tag(choice)
          }
        }.pickerStyle(.inline).labelsHidden()
      }
      themePicker
    }.card()
  }
  private var themePicker: some View {
    HStack {
      Text(L("Theme")).type(16, .semibold)
      Spacer()
      HStack(spacing: 3) {
        ForEach(m.themesUnlocked ? AppTheme.allCases : [.system, .light, .dark], id: \.self) { theme in
          let selected = m.theme == theme
          Button {
            m.theme = theme
          } label: {
            HStack(spacing: 6) {
              Image(systemName: theme.icon)
              Text(theme.title)
            }.type(13, .medium, selected ? m.theme.highlight : m.theme.muted)
              .frame(maxWidth: .infinity, minHeight: 30)
              .background(selected ? m.theme.surface : .clear, in: RoundedRectangle(cornerRadius: 7))
              .contentShape(Rectangle())
          }.buttonStyle(.plain)
            .accessibilityLabel(theme.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
      }.padding(3).frame(width: m.themesUnlocked ? 464 : controlWidth)
        .background(m.theme.subtleButton, in: RoundedRectangle(cornerRadius: 10))
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(L("Interfaces")).type(16, .semibold)
      picker(L("WAN interface"), $draft.wan, .wifi)
      picker(L("LAN interface"), $draft.lan, .ethernet)
      selectionRow(L("On WAN loss"), draft.policy.title) {
        Picker(L("On WAN loss"), selection: $draft.policy) {
          ForEach(DisconnectPolicy.allCases, id: \.self) { policy in
            Text(policy.title).tag(policy)
          }
        }.pickerStyle(.inline).labelsHidden()
      }
      Text(draft.policy.detail).type(13, .regular, m.theme.muted)
      m.theme.line.frame(height: 1)
      Text(L("LAN DNS")).type(16, .semibold)
      Text(L("Enter an IPv4 address only if the DNS server supplied by the LAN is unavailable.")).type(13, .regular, m.theme.muted)
      TextField(L("Leave blank to use automatic DNS"), text: $draft.customDNS).field()
      let selected = m.locked ? m.selectedConfig : m.snapshot.resolved(draft)
      let dns = m.snapshot.port(selected.lan).dns
      Text(L("Interface DNS   ") + (dns.isEmpty ? L("Unavailable") : dns.joined(separator: L(", ")))).mono(12, m.theme.muted)
      let samePort = !selected.lan.isEmpty && selected.lan == selected.wan
      let valid = !samePort && (draft.customDNS.isEmpty
        || (Block.number(draft.customDNS) != nil && (try? Rule.normalize(draft.customDNS)) != nil))
      HStack {
        if !valid {
          Text(samePort ? L("WAN and LAN must use different interfaces.") : L("Leave DNS blank or enter a valid IPv4 address."))
            .type(12, .regular, .errorText)
        } else if m.locked {
          Text(L("Stop routing to change network settings.")).type(12, .regular, m.theme.muted)
        } else if saved && draft == m.config {
          Text(L("Saved")).type(13, .medium, m.theme.secondary)
        }
        Spacer()
        Button(L("Save Settings")) {
          m.save(draft)
          saved = true
        }.buttonStyle(ActionStyle(
          bg: draft == m.config ? m.theme.subtleButton : m.theme.fill,
          fg: draft == m.config ? m.theme.ink : .white
        )).disabled(!valid || m.locked).opacity(valid && !m.locked ? 1 : 0.5)
      }
    }.card().disabled(m.locked)
    appearance
    Spacer()
  }
}

struct Preview: View {
  @ObservedObject var m: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L("Start routing?")).type(20, .bold)
      Text(L("XRoute will temporarily change IPv4 routes, DNS and local proxy exceptions. macOS will ask for administrator access.")).type(13, .regular, m.theme.muted).fixedSize(
        horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 13) {
        Text(
          m.wan.readyForWAN
            ? L("WAN  →  %@   ·   %@", m.wan.displayName, m.wan.gateway)
            : (m.config.policy == .useLAN ? L("WAN  →  %@   ·   Fallback", m.lan.displayName) : L("WAN unavailable"))
        ).type(14, .semibold, m.theme.highlight)
        Text(L("LAN  →  %@   ·   %@", m.lan.displayName, m.lan.gateway)).type(14, .semibold, m.theme.secondary)
        Text(L("LAN DNS   ") + m.servers.joined(separator: L(", "))).mono(12, m.theme.muted)
      }.frame(maxWidth: .infinity, alignment: .leading).padding().background(
        m.theme.canvas, in: RoundedRectangle(cornerRadius: 12))
      Text(L("Enabled rules: %@", m.config.active.count)).type(14, .semibold)
      if !m.config.active.isEmpty {
        ScrollView {
          VStack(alignment: .leading, spacing: 6) {
            ForEach(m.config.active) { Text($0.value).mono() }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.frame(height: min(120, CGFloat(m.config.active.count) * 23))
      }
      Text(m.config.policy.detail + L(" Stopping routing or quitting removes temporary settings.")).type(12, .regular, m.theme.muted).fixedSize(
        horizontal: false, vertical: true)
      HStack {
        Spacer()
        Button(L("Cancel")) { m.panel = nil }.keyboardShortcut(.cancelAction)
        Button(L("Authorize and Start")) { m.start() }.keyboardShortcut(.defaultAction)
      }
    }.padding(26).frame(width: 450).background(m.theme.surface)
      .tint(m.theme.fill).environment(\.appTheme, m.theme)
  }
}
struct Info: View {
  @State private var album = false
  @ObservedObject var m: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Mark().contentShape(Rectangle()).onTapGesture(count: 2) { album.toggle() }
        Text(album ? L("Paw Prints") : L("Using XRoute")).type(20, .bold)
        Spacer()
        if album {
          Button(L("Back to Help")) { album = false }
        } else {
          Button { album = true } label: {
            Image(systemName: "pawprint.fill").foregroundStyle(m.theme.muted).padding(5)
          }.buttonStyle(.plain).help(L("Paw Prints")).accessibilityLabel(L("Paw Prints"))
        }
      }
      if album {
        PawAlbum(m: m)
      } else {
      Text(L("1.  In Settings, choose two interfaces and a fallback policy.\n2.  Add subnets, IPv4 addresses or domain names in Rules.\n3.  Start routing, authorize it and compare routes in Route Check."))
        .lineSpacing(7)
      Text(L("Domains and DNS")).type(15, .semibold)
      Text(L("Add full names individually, without wildcards. LAN DNS refreshes A records every minute. Sites sharing an IP share a route. Subdomains use the same DNS but need separate rules."))
      Text(L("Proxies, VPNs and IPv6")).type(15, .semibold)
      Text(L("LAN rules bypass system proxies at 127.0.0.1. In-app proxies and encrypted DNS may bypass routing. macOS handles IPv6 and more specific routes."))
      Text(L("Use the menu bar icon after closing the window. Parallel lines mean LAN only. Quitting stops routing.")).foregroundStyle(m.theme.muted)
      }
      HStack {
        Spacer()
        Button(L("OK")) { m.panel = nil }.keyboardShortcut(.defaultAction)
      }
    }.type(14).lineSpacing(4).fixedSize(horizontal: false, vertical: true).padding(28).frame(
      width: 490
    ).background(m.theme.surface)
      .tint(m.theme.fill).environment(\.appTheme, m.theme)
  }
}


struct PawAlbum: View {
  @ObservedObject var m: Model
  var body: some View {
    let stamps = [
      ("fish.fill", L("Cat Companion"), L("Double-click XRoute in the sidebar and feed three fish (%@/3)", m.treats), m.treats == 3),
      ("paintpalette.fill", L("Colorist"), L("Click the version number seven times"), m.themesUnlocked),
      ("sparkles", L("Space Traveler"), L("Open Route Universe from the advanced menu or app icon"), m.visitedSpace),
      ("bubble.left.fill", L("Message Received"), L("Say hello to localhost in Route Check"), m.foundReply),
    ]
    let count = stamps.filter { $0.3 }.count
    HStack {
      SpaceCat(time: 0, happy: count == stamps.count).frame(width: 64, height: 64)
      Text(count == stamps.count ? L("Title unlocked · Chief Cat Butler") : L("Collect all paw prints to unlock a title"))
        .type(15, .semibold, m.theme.ink)
      Spacer()
      Text("\(count) / 4").mono(14, m.theme.highlight)
    }
    ForEach(stamps.indices, id: \.self) { index in
      let stamp = stamps[index]
      HStack(spacing: 12) {
        Tile(icon: stamp.0, color: stamp.3 ? m.theme.highlight : m.theme.muted)
        VStack(alignment: .leading, spacing: 4) {
          Text(stamp.1).type(14, .semibold, m.theme.ink)
          Text(stamp.2).type(12, .regular, m.theme.muted)
        }
        Spacer()
        Image(systemName: stamp.3 ? "pawprint.fill" : "circle.dashed")
          .foregroundStyle(stamp.3 ? m.theme.highlight : m.theme.muted)
      }.padding(12).background(m.theme.canvas, in: RoundedRectangle(cornerRadius: 12))
    }
  }
}
