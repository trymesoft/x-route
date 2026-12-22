import SwiftUI

struct Rules: View {
  @ObservedObject var m: Model
  @State private var search = ""
  @State private var deleting: Rule?
  @State private var hovered: Rule.ID?
  var filtered: [Rule] {
    m.config.rules.filter {
      search.isEmpty || $0.value.localizedCaseInsensitiveContains(search)
        || $0.kind.rawValue.contains(search)
    }
  }
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").foregroundStyle(m.theme.muted)
      TextField("搜索网段、IP 或域名", text: $search).textFieldStyle(.plain)
      if !search.isEmpty {
        Button {
          search = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
        }.buttonStyle(.plain)
      }
    }.card(12)
    Text(m.locked ? "分流运行中，请先关闭分流再编辑规则。" : "已启用的目标走内网出口。域名请逐个添加，支持多个 IPv4 解析结果。").type(
      13, .regular, m.theme.muted)
    VStack(spacing: 0) {
      HStack {
        Text("内网目标")
        Spacer()
        Text("类型").frame(width: 90)
        Text("启用").frame(width: 70)
        Text("操作").frame(width: 80)
      }.type(12, .medium, m.theme.muted).padding(.bottom, 13)
      m.theme.line.frame(height: 1)
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(filtered) { r in
            HStack {
              Tile(icon: r.kind.symbol, color: r.enabled ? m.theme.highlight : m.theme.muted, size: 32)
              Text(r.value).mono(14, r.enabled ? m.theme.ink : m.theme.muted).lineLimit(1).help(r.value)
              Spacer()
              Text(r.kind.rawValue).type(13, .regular, m.theme.muted).frame(width: 90)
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
                .accessibilityLabel("启用规则 " + r.value).frame(width: 70)
              HStack(spacing: 16) {
                Button {
                  m.panel = .edit(r)
                } label: {
                  Image(systemName: "pencil")
                }.help("编辑规则")
                Button {
                  deleting = r
                } label: {
                  Image(systemName: "trash")
                }.help("删除规则")
              }.buttonStyle(.plain).type(15, .medium, hovered == r.id ? m.theme.highlight : m.theme.muted).frame(width: 80)
            }.frame(height: 56).contentShape(Rectangle())
              .onHover { inside in
                if inside { hovered = r.id } else if hovered == r.id { hovered = nil }
              }
            m.theme.line.frame(height: 1)
          }
          if filtered.isEmpty {
            Text(search.isEmpty ? "点击右上角添加第一条规则。" : "没有匹配的规则").type(14, .regular, m.theme.muted).padding(
              50)
          }
        }
      }.disabled(m.locked)
      HStack {
        Text("共 \(m.config.rules.count) 条规则，已启用 \(m.config.active.count) 条")
        Spacer()
        Text("自动保存在本机")
      }.type(12, .regular, m.theme.muted)
    }.card()
      .alert(
        "删除这条规则？",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { r in
        Button("取消", role: .cancel) {}
        Button("删除", role: .destructive) {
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
      if m.config.rules.contains(where: { $0.value == v && $0.id != rule?.id }) { return "此规则已存在。" }
      if m.config.rules.count >= 512 && rule == nil { return "最多支持 512 条规则。" }
      return nil
    } catch { return error.localizedDescription }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text(rule == nil ? "添加内网规则" : "编辑内网规则").type(20, .bold)
      Text("输入一个网段、IP 地址或完整域名").type(13, .medium, m.theme.muted)
      TextField("例如 git.corp.example", text: $input).field()
      if input.isEmpty {
        Text("10.20.0.0/16   ·   10.20.1.8   ·   git.corp.example").mono(12, m.theme.muted)
      } else if let invalid {
        Text(invalid).type(12, .regular, .errorText)
      } else if let v = value {
        Text("\(Rule(value:v).kind.rawValue)   ·   \(v)   →   内网 \(m.lan.id)").type(13, .medium, m.theme.secondary)
          .lineLimit(2)
      }
      Toggle("启用这条规则", isOn: $enabled).toggleStyle(.switch).controlSize(.small)
      HStack {
        Spacer()
        Button("取消") { m.panel = nil }.keyboardShortcut(.cancelAction)
        Button("保存规则") {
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
      Text("查询实际出口").type(16, .semibold)
      Text("读取本机 IPv4 路由表。查询域名时会发送 DNS 请求，不会访问目标网站。").type(13, .regular, m.theme.muted)
      HStack {
        TextField("输入一个 IP 地址或域名", text: $m.query).field().onSubmit { m.check() }
          .onChange(of: m.query) { _, _ in
            m.results = []
            m.checkError = ""
          }
        Button(m.checking ? "查询中…" : "检测路由") { m.check() }.buttonStyle(ActionStyle()).disabled(
          m.checking)
      }
      HStack {
        Text("快速填入").type(12, .regular, m.theme.muted)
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
          Text("正在读取路由…").type(14, .medium, m.theme.muted)
        } else {
          HStack(spacing: 12) {
            Image(systemName: "globe")
            Image(systemName: "arrow.right").foregroundStyle(m.theme.muted)
            Image(systemName: "point.3.connected.trianglepath.dotted")
          }.type(22, .medium, m.theme.highlight).accessibilityHidden(true)
          Text("对比当前出口与分流后的预期出口").type(15, .semibold)
          Text("输入 IP 地址或域名，按回车键检测").type(13, .regular, m.theme.muted)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity).card()
    } else {
      HStack {
        Text("当前路由与开启分流后的预期出口").type(15, .semibold)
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
              Text("网关  " + (r.gateway.isEmpty ? "直连" : r.gateway)).type(12, .regular, m.theme.muted)
            }
            Spacer()
            Image(systemName: "arrow.right").type(14, .medium, m.theme.muted)
            ForEach([true, false], id: \.self) { current in
              let id = current ? r.device : r.expected
              let color = id == m.wan.id ? m.theme.highlight : (id == m.lan.id ? m.theme.secondary : m.theme.ink)
              VStack(alignment: .leading, spacing: 6) {
                Text(current ? "当前出口" : "预期出口").type(12, .regular, m.theme.muted)
                Text(id).mono(14, color)
              }.frame(minWidth: 88)
            }
            Badge(
              text: r.device == r.expected ? "一致" : "不一致",
              color: r.device == r.expected ? m.theme.secondary : .warning).frame(width: 64)
          }.card(16).padding(1)
        }
      }
    }
    Text("系统代理或 VPN 可能会改变应用的实际连接。此检测仅反映系统路由。").type(12, .regular, m.theme.muted)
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
    let detected = id.isEmpty ? "未检测到" : m.snapshot.port(id).name + "  ·  " + id
    let automatic = "自动选择  ·  " + detected
    let selected = ports.first { $0.id == value.wrappedValue }
    let manual = selected.map { $0.name + "  ·  " + $0.id } ?? value.wrappedValue + " · 不可用"
    let label = value.wrappedValue == Config.automatic ? automatic : manual
    return selectionRow(title, label) {
      Picker(title, selection: value) {
        Text("自动选择（优先\(preferred.title)）").tag(Config.automatic)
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
    HStack {
      Text("外观主题").type(16, .semibold)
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
    }.card()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("网卡分配").type(16, .semibold)
      picker("外网出口", $draft.wan, .wifi)
      picker("内网出口", $draft.lan, .ethernet)
      selectionRow("外网断开时", draft.policy.title) {
        Picker("外网断开时", selection: $draft.policy) {
          ForEach(DisconnectPolicy.allCases, id: \.self) { policy in
            Text(policy.title).tag(policy)
          }
        }.pickerStyle(.inline).labelsHidden()
      }
      Text(draft.policy.detail).type(13, .regular, m.theme.muted)
      m.theme.line.frame(height: 1)
      Text("内网 DNS").type(16, .semibold)
      Text("仅在内网自动获取的 DNS 不可用时，手动指定 DNS 的 IPv4 地址。").type(13, .regular, m.theme.muted)
      TextField("留空使用自动获取的 DNS", text: $draft.customDNS).field()
      let selected = m.locked ? m.selectedConfig : m.snapshot.resolved(draft)
      let dns = m.snapshot.port(selected.lan).dns
      Text("网卡 DNS   " + (dns.isEmpty ? "未获取" : dns.joined(separator: "、"))).mono(12, m.theme.muted)
      let samePort = !selected.lan.isEmpty && selected.lan == selected.wan
      let valid = !samePort && (draft.customDNS.isEmpty
        || (Block.number(draft.customDNS) != nil && (try? Rule.normalize(draft.customDNS)) != nil))
      HStack {
        if !valid {
          Text(samePort ? "外网出口和内网出口不能使用同一张网卡。" : "DNS 请留空或填写有效的 IPv4 地址。")
            .type(12, .regular, .errorText)
        } else if m.locked {
          Text("关闭分流后可修改设置。").type(12, .regular, m.theme.muted)
        } else if saved && draft == m.config {
          Text("已保存").type(13, .medium, m.theme.secondary)
        }
        Spacer()
        Button("保存设置") {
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
      Text("确认开启分流").type(20, .bold)
      Text("将临时设置 IPv4 路由、DNS 和本机代理例外，下一步需要 macOS 管理员授权。").type(13, .regular, m.theme.muted).fixedSize(
        horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 13) {
        Text(
          m.wan.readyForWAN
            ? "外网  →  \(m.wan.displayName)   ·   \(m.wan.gateway)"
            : (m.config.policy == .useLAN ? "外网  →  \(m.lan.displayName)   ·   临时回退" : "外网出口不可用")
        ).type(14, .semibold, m.theme.highlight)
        Text("内网  →  \(m.lan.displayName)   ·   \(m.lan.gateway)").type(14, .semibold, m.theme.secondary)
        Text("内网 DNS   " + m.servers.joined(separator: "、")).mono(12, m.theme.muted)
      }.frame(maxWidth: .infinity, alignment: .leading).padding().background(
        m.theme.canvas, in: RoundedRectangle(cornerRadius: 12))
      Text("已启用 \(m.config.active.count) 条规则").type(14, .semibold)
      if !m.config.active.isEmpty {
        ScrollView {
          VStack(alignment: .leading, spacing: 6) {
            ForEach(m.config.active) { Text($0.value).mono() }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.frame(height: min(120, CGFloat(m.config.active.count) * 23))
      }
      Text(m.config.policy.detail + "关闭分流或退出时会清理临时配置。").type(12, .regular, m.theme.muted).fixedSize(
        horizontal: false, vertical: true)
      HStack {
        Spacer()
        Button("取消") { m.panel = nil }.keyboardShortcut(.cancelAction)
        Button("授权并开启") { m.start() }.keyboardShortcut(.defaultAction)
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
        Text(album ? "爪印收集册" : "使用 XRoute").type(20, .bold)
        Spacer()
        if album {
          Button("返回说明") { album = false }
        } else {
          Button { album = true } label: {
            Image(systemName: "pawprint.fill").foregroundStyle(m.theme.muted).padding(5)
          }.buttonStyle(.plain).help("爪印收集册").accessibilityLabel("爪印收集册")
        }
      }
      if album {
        PawAlbum(m: m)
      } else {
      Text("1.  在网络设置中选择不同的内外网卡和断开策略。\n2.  在分流规则中添加公司网段、IPv4 或完整域名。\n3.  开启分流并授权，再用路由检测对比内外网出口。")
        .lineSpacing(7)
      Text("域名和 DNS").type(15, .semibold)
      Text("请逐个添加完整域名，不支持通配符。应用每分钟用内网 DNS 刷新 A 记录，同一 IP 上的其他域名也会走内网出口。子域名会使用同一 DNS，路由需单独添加。")
      Text("代理、VPN 与 IPv6").type(15, .semibold)
      Text("分流时为指向 127.0.0.1 的系统代理添加内网直连例外。应用内代理和加密 DNS 可能绕过分流。IPv6 和更具体的已有路由仍由系统决定。")
      Text("关闭窗口后，点菜单栏的交叉线路图标可以开关分流。仅使用内网出口时图标为两条平行线。退出应用会关闭分流。").foregroundStyle(m.theme.muted)
      }
      HStack {
        Spacer()
        Button("知道了") { m.panel = nil }.keyboardShortcut(.defaultAction)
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
      ("fish.fill", "猫咪合伙人", "双击侧栏 XRoute 文字，喂三条小鱼（\(m.treats)/3）", m.treats == 3),
      ("paintpalette.fill", "调色师", "左下角版本号藏着七次点击的秘密", m.themesUnlocked),
      ("sparkles", "星际旅客", "从高级菜单或左上角图标进入路由宇宙", m.visitedSpace),
      ("bubble.left.fill", "收到回信", "去路由检测里问候一下 localhost", m.foundReply),
    ]
    let count = stamps.filter { $0.3 }.count
    HStack {
      SpaceCat(time: 0, happy: count == stamps.count).frame(width: 64, height: 64)
      Text(count == stamps.count ? "荣誉称号 · 首席铲屎官" : "收集全部爪印，解锁神秘称号")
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
