import SwiftUI

struct Root: View {
  @ObservedObject var m: Model
  @State private var summon = 0
  var body: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 10) {
          Mark().contentShape(Rectangle()).onTapGesture(count: 5) { m.openUniverse() }
          Text("XRoute").font(.system(size: 23, weight: .bold, design: .rounded)).foregroundStyle(
            m.theme.ink)
            .onTapGesture(count: 2) { summon += 1 }
        }
        .padding(.leading, 12).padding(.top, 48).padding(.bottom, 32)
        ForEach(Page.allCases, id: \.self) { p in
          if p == .settings {
            Spacer().frame(maxWidth: .infinity).overlay(alignment: .trailing) {
              if !m.showingUniverse && m.panel == nil { SidebarCat(m: m, summon: summon) }
            }
          }
          let selected = m.page == p
          Button {
            m.page = p
          } label: {
            HStack(spacing: 8) {
              Image(systemName: p.icon).frame(width: 20).font(.system(size: 16, weight: .medium))
              Text(p.title).fixedSize()
              Spacer()
              if p == .rules {
                Text("\(m.config.active.count)").type(11, .semibold, selected ? m.theme.highlight : m.theme.muted)
                  .frame(width: 20, height: 20).background(
                    (selected ? m.theme.highlight : m.theme.muted).opacity(0.15),
                    in: RoundedRectangle(cornerRadius: 6))
              }
            }.padding(.horizontal, 12).frame(height: 36)
              .type(14, selected ? .semibold : .medium, selected ? m.theme.highlight : m.theme.sidebarLabel)
              .background(
                selected ? m.theme.highlight.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8)
              )
              .contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
        Divider().opacity(0.5).padding(.vertical, 9)
        HStack(spacing: 0) {
          Button { m.panel = .info } label: {
            HStack {
              Image(systemName: "info.circle")
              Text(L("Help"))
              Spacer()
            }.type(13, .medium, m.theme.muted).frame(height: 30).contentShape(Rectangle())
          }
          Button { m.tapVersion() } label: {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            Text("v" + (version as? String ?? "dev"))
              .type(11, .medium, m.themesUnlocked ? m.theme.highlight : m.theme.muted)
              .frame(minWidth: 38, minHeight: 30).contentShape(Rectangle())
          }
        }.buttonStyle(.plain).padding(.horizontal, 16).padding(.bottom, 20)
      }.padding(.horizontal, 16).frame(width: 193)
        .background(
          LinearGradient(
            colors: m.theme.sidebar, startPoint: .top, endPoint: .bottom))
      m.theme.line.frame(width: 1)
      VStack(alignment: .leading, spacing: 20) {
        HStack {
          Text(m.page.title).type(24, .semibold)
          Spacer()
          if m.page == .rules {
            Button {
              m.panel = .edit(nil)
            } label: {
              Label(L("Add Rule"), systemImage: "plus")
            }
            .buttonStyle(ActionStyle()).disabled(m.locked).opacity(m.locked ? 0.45 : 1)
          } else {
            Button {
              m.refresh()
            } label: {
              HStack(spacing: 7) {
                Image(systemName: "arrow.clockwise")
                Text(L("Updated %@", m.updated.formatted(date:.omitted,time:.standard)))
              }
              .type(12, .medium, m.theme.muted).padding(8).contentShape(Rectangle())
            }.buttonStyle(.plain).help(L("Refresh network status"))
          }
        }.frame(height: 38)
        switch m.page {
        case .overview: Home(m: m)
        case .rules: Rules(m: m)
        case .inspect: Inspect(m: m)
        case .settings: Settings(m: m)
        }
      }.padding(.horizontal, 32).padding(.top, 28).padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(m.theme.canvas)
    }.frame(minWidth: 940, minHeight: 705).ignoresSafeArea()
      .disabled(m.showingUniverse)
      .accessibilityHidden(m.showingUniverse)
      .overlay {
        if m.showingUniverse { Universe(m: m).ignoresSafeArea() }
      }
      .tint(m.theme.fill)
      .environment(\.appTheme, m.theme)
      .environment(\.locale, Locale(identifier: AppLanguage.current.rawValue))
      .sheet(item: $m.panel) { panel in
        switch panel {
        case .edit(let r): Editor(m: m, rule: r)
        case .preview: Preview(m: m)
        case .info: Info(m: m)
        }
      }
      .alert(
        "XRoute", isPresented: Binding(get: { m.error != nil }, set: { if !$0 { m.error = nil } })
      ) {
        Button(L("OK")) { m.error = nil }
      } message: {
        Text(m.error ?? "")
      }
  }
}

struct Home: View {
  @ObservedObject var m: Model
  var body: some View {
    VStack(spacing: 16) {
      ZStack(alignment: .trailing) {
        LinearGradient(
          colors: m.theme.banner(running: m.phase == .running), startPoint: .leading,
          endPoint: .trailing)
        MapArt(
          wan: m.wan.medium, lan: m.lan.medium,
          wanActive: m.phase == .running && m.wan.ready,
          lanActive: m.phase.active && m.lan.ready
        ).offset(x: 8)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 12) {
            Circle().fill(m.phase == .lanOnly ? Color(0xFFD183) : (m.phase.active ? Color(0x65FFCE) : .white.opacity(0.83))).frame(
              width: 9, height: 9
            ).padding(5).background(.white.opacity(0.17), in: Circle())
            Text(m.phase.title).type(22, .semibold, .white)
          }
          Text(m.routeSummary).type(13, .medium, .white.opacity(0.88)).padding(.top, 8)
          Button {
            m.toggle()
          } label: {
            HStack(spacing: 7) {
              if m.phase == .starting || m.phase == .stopping {
                ProgressView().controlSize(.small)
              } else {
                Image(systemName: "power")
              }
              Text(m.phase == .idle ? L("Start Routing") : (m.phase == .starting ? L("Cancel Start") : L("Stop Routing")))
            }
          }.buttonStyle(ActionStyle(bg: m.theme.bannerButton, fg: m.theme.bannerInk)).disabled(m.phase == .stopping)
            .padding(.top, 20)
        }.padding(.leading, 28).frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 168).clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: Color.heroShadow, radius: 4, y: 2)
      HStack(spacing: 16) {
        PortCard(port: m.wan, isWAN: true)
        PortCard(port: m.lan, isWAN: false)
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(L("LAN Rules")).type(16, .semibold)
          Text(L("%@ enabled", m.config.active.count)).type(12, .medium, m.theme.muted)
          Spacer()
          Button {
            m.page = .rules
          } label: {
            HStack(spacing: 4) {
              Text(L("Manage Rules"))
              Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
            }.type(13, .medium, m.theme.highlight)
          }.buttonStyle(.plain)
        }
        if m.config.rules.isEmpty {
          Text(L("No rules enabled. Only local subnets and LAN DNS use the LAN interface.")).type(13, .regular, m.theme.muted).frame(height: 50)
        } else {
          ScrollView {
            LazyVStack(spacing: 0) {
              ForEach(m.config.rules) { rule in
                HStack(spacing: 12) {
                  Tile(icon: rule.kind.symbol, color: rule.enabled ? m.theme.highlight : m.theme.muted, size: 30)
                  Text(rule.value).mono(14, rule.enabled ? m.theme.ink : m.theme.muted).lineLimit(1)
                  Text(rule.kind.title).type(12, .regular, m.theme.muted)
                  Spacer()
                  if rule.enabled {
                    Image(systemName: "arrow.right").type(12, .regular, m.theme.muted)
                    Text(L("LAN ") + m.lan.id).type(13, .medium, m.theme.secondary)
                  } else {
                    Text(L("Disabled")).type(13, .regular, m.theme.muted)
                  }
                }.frame(height: 40)
              }
            }
          }.frame(maxHeight: .infinity)
        }
      }.card(16).frame(minHeight: 126)
      HStack(spacing: 8) {
        Image(systemName: m.snapshot.proxy ? "exclamationmark.circle" : "info.circle").type(
          15, .medium, m.snapshot.proxy ? Color.warning : m.theme.muted)
        Text(m.snapshot.proxy ? L("LAN destinations bypass the local system proxy. Configure in-app proxies separately.") : L("Routing affects IPv4 only. Stopping routing or quitting removes temporary routes."))
          .type(12, .regular, m.theme.muted)
        Spacer()
      }.padding(.horizontal, 4)
    }
  }
}

struct PortCard: View {
  @Environment(\.appTheme) private var theme
  let port: Port, isWAN: Bool
  var body: some View {
    VStack(spacing: 12) {
      HStack(spacing: 10) {
        Tile(
          icon: port.medium.icon, color: isWAN ? theme.highlight : theme.secondary,
          size: 40)
        VStack(alignment: .leading, spacing: 3) {
          Text((isWAN ? L("WAN · ") : L("LAN · ")) + port.medium.title).type(15, .semibold)
          Text(port.id.isEmpty ? port.name : port.id + "  /  " + port.name)
            .type(11, .regular, theme.muted).lineLimit(1)
        }
        Spacer()
        HStack(spacing: 6) {
          Circle().fill(port.ready ? theme.secondary : Color.warning).frame(width: 6, height: 6)
          Text(port.ready ? L("Connected") : L("Not ready")).type(12, .medium, theme.muted)
        }
      }
      theme.line.frame(height: 1)
      HStack {
        Text(L("IP address")).type(13, .regular, theme.muted)
        Spacer()
        Text(port.ip.isEmpty ? "—" : port.ip).mono()
      }
      HStack {
        Text(L("Gateway")).type(13, .regular, theme.muted)
        Spacer()
        Text(port.gateway.isEmpty ? "—" : port.gateway).mono()
      }
    }.card(20).frame(maxWidth: .infinity)
  }
}
