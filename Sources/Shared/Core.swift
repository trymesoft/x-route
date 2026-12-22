import Foundation
import SystemConfiguration

struct Problem: LocalizedError {
  let message: String
  init(_ text: String) { message = text }
  var errorDescription: String? { message }
}

@discardableResult
func run(_ path: String, _ arguments: [String]) throws -> String {
  try autoreleasepool {
    let p = Process()
    let pipe = Pipe()
    // Foundation keeps the read end open until an autorelease pool drains, which never happens
    // in the helper's long-running loop. One leaked descriptor per call exhausts the fd limit,
    // and the next spawn then fails with EBADF, so close both ends deterministically.
    defer {
      try? pipe.fileHandleForReading.close()
      try? pipe.fileHandleForWriting.close()
    }
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = arguments
    if path == "/usr/bin/dig" {
      p.environment = ["HOME": "/var/empty", "PATH": "/usr/bin:/bin", "LC_ALL": "C"]
    }
    p.standardOutput = pipe
    p.standardError = pipe
    p.standardInput = FileHandle.nullDevice
    do { try p.run() } catch {
      throw Problem(L("Could not run %@: %@", path, error.localizedDescription))
    }
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw Problem(output.isEmpty ? L("Command failed") : output) }
    return output
  }
}

// A session inherits the 256-descriptor soft limit of the app that launched it. Return the
// effective soft limit; never lower one that is already higher.
@discardableResult
func raiseDescriptorLimit(_ soft: UInt64 = 4096) -> UInt64 {
  var limit = rlimit()
  guard getrlimit(RLIMIT_NOFILE, &limit) == 0 else { return 0 }
  if limit.rlim_cur < min(soft, limit.rlim_max) {
    limit.rlim_cur = min(soft, limit.rlim_max)
    setrlimit(RLIMIT_NOFILE, &limit)
  }
  return getrlimit(RLIMIT_NOFILE, &limit) == 0 ? limit.rlim_cur : 0
}

struct Block: Hashable {
  let address: UInt32
  let bits: Int
  var mask: UInt32 { UInt32.max << (32 - bits) }
  var ip: String { Self.format(address) }
  var value: String { bits == 32 ? ip : "\(ip)/\(bits)" }
  var routeArgs: [String] {
    bits == 32 ? ["-host", ip] : ["-net", ip, "-netmask", Self.format(mask)]
  }
  static func format(_ n: UInt32) -> String {
    [24, 16, 8, 0].map { String((n >> $0) & 255) }.joined(separator: ".")
  }
  static func number(_ s: String) -> UInt32? {
    var a = in_addr()
    guard inet_pton(AF_INET, s, &a) == 1, !s.utf8.contains(0) else { return nil }
    return UInt32(bigEndian: a.s_addr)
  }
  init?(_ value: String) {
    let parts = value.components(separatedBy: "/")
    guard parts.count <= 2, let n = Self.number(parts[0]),
      let b = Int(parts.count == 2 ? parts[1] : "32"), (1...32).contains(b)
    else { return nil }
    bits = b
    address = n & (UInt32.max << (32 - b))
  }
  func contains(_ other: Block) -> Bool { bits <= other.bits && other.address & mask == address }
  func overlaps(_ other: Block) -> Bool { contains(other) || other.contains(self) }
}

enum Kind: String {
  var title: String { L(rawValue) }
  case net = "Subnet"
  case host = "IP address"
  case domain = "Domain"
  var symbol: String {
    switch self {
    case .net: "square.stack.3d.up"
    case .host: "server.rack"
    case .domain: "globe"
    }
  }
}
struct Rule: Identifiable, Codable, Equatable {
  var id = UUID()
  var value: String
  var enabled = true
  var kind: Kind {
    guard let b = Block(value) else { return .domain }
    return b.bits == 32 ? .host : .net
  }
  static func normalize(_ raw: String) throws -> String {
    var v = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if let b = Block(v) {
      guard b.bits >= 2,
        !["0.0.0.0/8", "127.0.0.0/8", "169.254.0.0/16", "224.0.0.0/3"].contains(where: {
          b.overlaps(Block($0)!)
        })
      else { throw Problem(L("Default, loopback, link-local and reserved addresses are not allowed.")) }
      return b.value
    }
    if v.hasSuffix(".") { v.removeLast() }
    let labels = v.components(separatedBy: ".")
    guard labels.count >= 2, v.count <= 253, labels.last!.contains(where: { $0.isLetter }),
      labels.allSatisfy({ label in
        (1...63).contains(label.count) && !label.hasPrefix("-") && !label.hasSuffix("-")
          && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
      })
    else { throw Problem(L("Enter an IPv4 address, CIDR subnet or full domain without a scheme, port or path.")) }
    return v
  }
}
enum DisconnectPolicy: String, Codable, CaseIterable {
  case useLAN, stop
  var title: String { self == .useLAN ? L("Switch to LAN") : L("Stop routing and restore system routes") }
  var detail: String {
    self == .useLAN
      ? L("Use LAN until WAN returns. Stop routing if LAN disconnects.")
      : L("Stop if either link fails. Restart routing manually after reconnecting.")
  }
}

struct Config: Codable, Equatable {
  // Keep the old on-disk key so existing interface assignments survive the upgrade.
  enum CodingKeys: String, CodingKey {
    case wan = "wifi"
    case lan, interfaceVersion, onDisconnect, customDNS, rules
  }
  static let automatic = "auto"
  var wan = automatic
  var lan = automatic
  // Absent in 1.2 and earlier, which saved the defaults even on rule-only edits.
  var interfaceVersion: Int? = 2
  var onDisconnect: DisconnectPolicy?
  var policy: DisconnectPolicy {
    get { onDisconnect ?? .useLAN }
    set { onDisconnect = newValue }
  }
  var customDNS = ""
  var rules = [
    Rule(value: "192.168.0.0/16"), Rule(value: "10.0.0.0/8", enabled: false),
    Rule(value: "172.16.0.0/12", enabled: false),
  ]
  var active: [Rule] { rules.filter(\.enabled) }
  var domains: [String] { active.filter { $0.kind == .domain }.map(\.value) }

  mutating func validateInterfaces(in snapshot: Snapshot) {
    guard !snapshot.ports.isEmpty, (interfaceVersion ?? 0) < 2 else { return }
    let legacy = interfaceVersion == nil
    let defaults = legacy && wan == "en0" && lan == "en7"
    func validate(_ id: String, as medium: Medium) -> String {
      if defaults || id == Self.automatic { return Self.automatic }
      guard let port = snapshot.ports.first(where: { $0.id == id }) else {
        // A manually pinned USB adapter may only be temporarily unplugged.
        return legacy ? Self.automatic : id
      }
      return port.medium == medium || port.medium == .unknown ? id : Self.automatic
    }
    wan = validate(wan, as: .wifi)
    lan = validate(lan, as: .ethernet)
    interfaceVersion = 2
  }
}

func storeValue(_ store: SCDynamicStore, _ key: String) -> [String: Any] {
  SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any] ?? [:]
}
enum Medium {
  case wifi, ethernet, unknown

  var title: String {
    switch self {
    case .wifi: "Wi-Fi"
    case .ethernet: L("Ethernet")
    case .unknown: L("Interface")
    }
  }
  var icon: String {
    switch self {
    case .wifi: "wifi"
    case .ethernet: "cable.connector.horizontal"
    case .unknown: "network"
    }
  }

  init(hardware: String?) {
    if hardware == kSCEntNetAirPort as String || hardware == kSCNetworkInterfaceTypeIEEE80211 as String {
      self = .wifi
    } else if hardware == kSCNetworkInterfaceTypeEthernet as String {
      self = .ethernet
    } else { self = .unknown }
  }
}

struct Port: Identifiable, Equatable {
  let id: String, name: String
  var ip = "", mask = "", gateway = ""
  var dns: [String] = []
  var medium: Medium = .unknown
  var subnet: Block? {
    guard let m = Block.number(mask), m != 0, m == UInt32.max << m.trailingZeroBitCount else {
      return nil
    }
    return Block("\(ip)/\(m.nonzeroBitCount)")
  }
  var ready: Bool {
    subnet != nil && Block.number(gateway) != nil && gateway != "0.0.0.0"
      && ip != "0.0.0.0" && !ip.hasPrefix("169.254.")
  }
  var readyForWAN: Bool { ready && !dns.isEmpty }
  var displayName: String { id.isEmpty ? L("None") : "\(medium.title) · \(id)" }
}
struct Snapshot: Equatable {
  var ports: [Port] = []
  var proxy = false
  var primary = ""
  func port(_ id: String) -> Port {
    ports.first { $0.id == id } ?? Port(id: id, name: id.isEmpty ? L("No interface detected") : L("Disconnected"))
  }

  // Service order breaks ties. Never infer hardware from a user-editable name or en number.
  func automatic(_ medium: Medium, excluding other: String = Config.automatic) -> String {
    let available = ports.filter { $0.id != other && $0.medium != .unknown }
    let candidates = available.filter { $0.medium == medium }
    if medium == .wifi, let online = candidates.first(where: \.readyForWAN) {
      return online.id
    }
    // With one role pinned, the other may use a second adapter of the same type.
    if medium == .wifi, other != Config.automatic, let second = available.first(where: \.readyForWAN) {
      return second.id
    }
    if let ready = candidates.first(where: \.ready) { return ready.id }
    if other != Config.automatic, let second = available.first(where: \.ready) { return second.id }
    return candidates.first?.id ?? ""
  }

  func resolved(_ config: Config) -> Config {
    var selected = config
    if config.wan == Config.automatic { selected.wan = automatic(.wifi, excluding: config.lan) }
    if config.lan == Config.automatic { selected.lan = automatic(.ethernet, excluding: config.wan) }
    return selected
  }
  static func read() -> Snapshot {
    var result = Snapshot()
    guard let store = SCDynamicStoreCreate(nil, "XRoute" as CFString, nil, nil) else {
      return result
    }
    func get(_ key: String) -> [String: Any] { storeValue(store, key) }
    let proxies = SCDynamicStoreCopyProxies(store) as? [String: Any] ?? [:]
    result.proxy = ["HTTPEnable", "HTTPSEnable", "SOCKSEnable", "ProxyAutoConfigEnable"].contains {
      proxies[$0] as? Int == 1
    }
    result.primary = get("State:/Network/Global/IPv4")["PrimaryInterface"] as? String ?? ""
    let services = get("Setup:/Network/Global/IPv4")["ServiceOrder"] as? [String] ?? []
    lazy var interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
    for sid in services {
      let key = ":/Network/Service/" + sid
      let interface = get("Setup" + key + "/Interface")
      guard let dev = interface["DeviceName"] as? String,
        (dev.hasPrefix("en") || interface["Type"] as? String == "Ethernet"),
        !result.ports.contains(where: { $0.id == dev })
      else { continue }
      let disconnected =
        get("State:/Network/Interface/" + dev + "/Link")["Active"] as? Bool == false
      let state = disconnected ? [:] : get("State" + key + "/IPv4")
      let name = get("Setup" + key)["UserDefinedName"] as? String ?? dev
      var p = Port(id: dev, name: name)
      // On macOS even Wi-Fi can have Type=Ethernet. Hardware identifies the physical port.
      p.medium = Medium(hardware: interface[kSCPropNetInterfaceHardware as String] as? String)
      if p.medium == .unknown,
        let device = interfaces.first(where: { SCNetworkInterfaceGetBSDName($0) as String? == dev })
      {
        p.medium = Medium(hardware: SCNetworkInterfaceGetInterfaceType(device) as String?)
      }
      p.ip = (state["Addresses"] as? [String])?.first ?? ""
      p.mask = (state["SubnetMasks"] as? [String])?.first ?? ""
      p.gateway = state["Router"] as? String ?? ""
      let servers =
        get("Setup" + key + "/DNS")["ServerAddresses"]
        ?? get("State" + key + "/DNS")["ServerAddresses"]
      p.dns = (servers as? [String] ?? []).filter { Block.number($0) != nil }
      result.ports.append(p)
    }
    return result
  }
}

struct Plan {
  static let internet = [Block("0.0.0.0/1")!, Block("128.0.0.0/1")!]
  let wan: Port, lan: Port
  let servers: [String]
  let domains: [String]
  var lanOnly: Bool { !wan.readyForWAN }
  var defaultPort: Port { lanOnly ? lan : wan }
  var defaultDNS: [String] { lanOnly ? servers : wan.dns }
  var local: [Block] = []
  init(_ cfg: Config, _ snapshot: Snapshot) throws {
    let selected = snapshot.resolved(cfg)
    wan = snapshot.port(selected.wan)
    lan = snapshot.port(selected.lan)
    domains = cfg.domains
    servers = cfg.customDNS.isEmpty ? lan.dns : [cfg.customDNS]
    guard !lan.id.isEmpty else { throw Problem(L("No LAN interface detected. Choose one in Settings.")) }
    guard wan.id != lan.id else { throw Problem(L("Choose two different interfaces.")) }
    guard lan.ready, let l = lan.subnet else {
      throw Problem(L("LAN interface %@ is unavailable. Check the connection, IPv4 address and gateway.", lan.id))
    }
    guard !snapshot.primary.hasPrefix("utun") else { throw Problem(L("A VPN controls the default route. Check your network settings.")) }
    if let w = wan.subnet, w.overlaps(l) {
      throw Problem(L("WAN and LAN subnets overlap. Choose separate subnets."))
    }
    if !cfg.customDNS.isEmpty {
      guard Block(cfg.customDNS)?.bits == 32, try Rule.normalize(cfg.customDNS) == cfg.customDNS else {
        throw Problem(L("LAN DNS requires a valid IPv4 address."))
      }
    }
    if lanOnly {
      guard cfg.policy == .useLAN else {
        throw Problem(L("WAN unavailable. Check the connection, IPv4 address, gateway and DNS."))
      }
      return
    }

    guard domains.isEmpty || !servers.isEmpty else { throw Problem(L("Enter a LAN DNS server in Settings.")) }
    for v in cfg.active.map(\.value) + servers {
      let value = try Rule.normalize(v)
      if let b = Block(value) {
        if servers.contains(v) && b.bits != 32 { throw Problem(L("DNS requires an IPv4 address.")) }
        try include(b)
      } else if servers.contains(v) {
        throw Problem(L("DNS requires an IPv4 address."))
      }
    }
  }
  mutating func include(_ b: Block) throws {
    if lanOnly { return }
    guard let w = wan.subnet, let l = lan.subnet else { throw Problem(L("Incomplete interface information.")) }
    guard !w.contains(b),
      !wan.dns.contains(where: { b.contains(Block($0)!) && !w.contains(Block($0)!) })
    else {
      throw Problem(L("%@ conflicts with the WAN subnet or DNS.", b.value))
    }
    if l.contains(b) || local.contains(where: { $0.contains(b) }) { return }
    local.removeAll { b.contains($0) }
    local.append(b)
  }
  func expected(_ ip: Block) -> String {
    if lanOnly { return lan.id }
    if wan.subnet?.contains(ip) == true { return wan.id }
    return lan.subnet?.contains(ip) == true || local.contains(where: { $0.contains(ip) })
      ? lan.id : wan.id
  }
}

struct RouteInfo {
  var fields = [String: String]()
  var device: String { fields["interface"] ?? "" }
  var gateway: String { fields["gateway"] ?? "" }
  init(_ args: [String]) throws {
    let s = try run("/sbin/route", ["-n", "get"] + args)
    for line in s.split(separator: "\n") {
      let parts = line.components(separatedBy: ": ")
      if parts.count == 2 {
        fields[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1].trimmingCharacters(
          in: .whitespaces)
      }
    }
    guard !device.isEmpty else { throw Problem(L("No valid route found.")) }
  }
}

func resolve(_ domain: String, servers: [String]) throws -> [Block] {
  for server in servers {
    guard Block.number(server) != nil else { continue }
    let out = try? run(
      "/usr/bin/dig", ["-4", "@" + server, domain + ".", "A", "+short", "+time=2", "+tries=1"])
    let ips =
      out?.components(separatedBy: .newlines).compactMap { Block($0) }.filter { $0.bits == 32 }
      ?? []
    if !ips.isEmpty { return ips }
  }
  throw Problem(L("LAN DNS could not resolve %@. Check the domain and DNS settings.", domain))
}

struct Request: Codable {
  var config: Config
  let token: UUID
  let pid: Int32
  var language: AppLanguage? = nil
  // Only an initially unresolved automatic WAN may be filled in during a session.
  var pendingWANExclusion: String?
  mutating func bindMissingWAN(in snapshot: Snapshot) {
    guard config.wan.isEmpty, let exclusion = pendingWANExclusion else { return }
    let candidate = snapshot.automatic(.wifi, excluding: exclusion)
    if candidate != config.lan && snapshot.port(candidate).readyForWAN {
      config.wan = candidate
    }
  }
  var marker: String { "/private/tmp/xroute-" + token.uuidString }
  var status: String { "State:/XRoute/" + token.uuidString }
  var alive: Bool { pid > 1 && kill(pid, 0) == 0 && access(marker, F_OK) == 0 }
}
