import Foundation

final class Fake: Routing {
  var current = Set<Entry>()
  var failAt: Int?
  var writes = 0
  func table() -> Set<Entry> { current }
  func change(_ action: String, _ entry: Entry) throws {
    writes += 1
    if writes == failAt { throw Problem("mock failure") }
    if action == "add" { current.insert(entry) } else { current.remove(entry) }
  }
}
@main struct Suite {
  static func main() throws {
    var n = 0
    func expect(_ value: Bool, _ what: String) {
      precondition(value, what)
      n += 1
    }
    for s in [
      "*.example.org", "example.org:8080", "0.0.0.0/0", "127.0.0.1", "224.0.0.1", "1.2.3.999",
      "11.1.1.1/33", "abc..abc", "https://corp.local", "-a.b", "::1", "192.168.1.1; ls",
      "10.0.0.1/1", "169.254.0.1",
    ] {
      expect((try? Rule.normalize(s)) == nil, s)
    }
    expect(try Rule.normalize("  Example.ORG. ") == "example.org", "domain")
    expect(try Rule.normalize("10.1.2.38/20") == "10.1.0.0/20", "mask")
    expect(try Rule.normalize("10.1.2.38/32") == "10.1.2.38", "ip")
    expect(
      ProxyExceptions.merge(["*.local", "example.org"], ["EXAMPLE.ORG", "10.5.1.1", "10.5.1.1"])
        == ["*.local", "example.org", "10.5.1.1"], "preserve proxy exceptions")
    let w = Port(
      id: "en0", name: "Wi-Fi", ip: "10.159.50.19", mask: "255.255.255.0", gateway: "10.159.50.135",
      dns: ["10.159.50.135"], medium: .wifi)
    let l = Port(
      id: "en7", name: "Ethernet", ip: "192.168.218.48", mask: "255.255.255.0",
      gateway: "192.168.218.254", dns: ["192.168.163.206", "192.168.163.207"], medium: .ethernet)
    let sn = Snapshot(ports: [w, l])
    expect(Medium(hardware: "AirPort") == .wifi, "Wi-Fi setup hardware")
    expect(Medium(hardware: "IEEE80211") == .wifi, "Wi-Fi interface type")
    expect(Medium(hardware: "Ethernet") == .ethernet, "Ethernet hardware")
    expect(Medium(hardware: nil) == .unknown, "missing hardware")
    let cable = Port(
      id: "en0", name: "Ethernet", ip: "192.168.218.11", mask: l.mask,
      gateway: l.gateway, dns: l.dns, medium: .ethernet)
    let hotspot = Port(
      id: "en1", name: "手机热点", ip: w.ip, mask: w.mask, gateway: w.gateway, dns: w.dns, medium: .wifi)
    let other = Snapshot(ports: [cable, hotspot])
    let corrected = try Plan(Config(), other)
    expect(corrected.wan == hotspot && corrected.lan == cable, "en0 is Ethernet")
    expect(corrected.expected(Block("192.168.218.20")!) == "en0", "wired target")
    expect(corrected.expected(Block("1.1.1.1")!) == "en1", "wireless target")
    let onlyCable = try Plan(Config(), Snapshot(ports: [cable]))
    expect(onlyCable.wan.id.isEmpty && onlyCable.lanOnly, "no Wi-Fi device")
    var late = Request(config: Snapshot(ports: [cable]).resolved(Config()), token: UUID(),
                       pid: 100, pendingWANExclusion: Config.automatic)
    late.bindMissingWAN(in: Snapshot(ports: [cable, l]))
    expect(late.config.wan.isEmpty, "default auto waits for Wi-Fi")
    late.bindMissingWAN(in: other)
    expect(try !Plan(late.config, other).lanOnly && late.config.wan == hotspot.id, "bind late Wi-Fi")
    late.bindMissingWAN(in: sn)
    expect(late.config.wan == hotspot.id, "never replace bound WAN")
    let unavailable = Config(wan: "en99", lan: cable.id)
    var explicit = Request(config: unavailable, token: UUID(), pid: 100)
    explicit.bindMissingWAN(in: other)
    expect(explicit.config == unavailable, "manual missing WAN stays pinned")
    expect((try? Plan(Config(), Snapshot())) == nil, "no devices")

    let idle = Port(id: "en3", name: "Wi-Fi", medium: .ethernet)
    var linkLocal = l
    linkLocal.ip = "169.254.1.2"
    let unknown = Port(id: "en8", name: "Ethernet", ip: l.ip, mask: l.mask, gateway: l.gateway)
    let multiple = Snapshot(ports: [unknown, idle, linkLocal, cable, hotspot])
    expect(multiple.automatic(.ethernet) == cable.id, "prefer ready cable, ignore names")
    expect(multiple.automatic(.wifi) == hotspot.id, "renamed Wi-Fi")
    expect(Snapshot(ports: [unknown]).automatic(.ethernet).isEmpty, "no guessing unknown type")
    let twoReady = Snapshot(ports: [l, cable, hotspot])
    expect(twoReady.automatic(.ethernet) == l.id, "system order breaks ties")
    let pinned = other.resolved(Config())
    expect(twoReady.resolved(pinned).lan == cable.id, "session keeps its device")
    expect((try? Plan(pinned, Snapshot(ports: [l, hotspot]))) == nil, "session keeps missing LAN pinned")

    let oldJSON = #"{"wifi":"en0","lan":"en7","rules":[],"customDNS":"192.168.218.254"}"#
    var legacy = try JSONDecoder().decode(Config.self, from: Data(oldJSON.utf8))
    expect(legacy.interfaceVersion == nil, "legacy config decoded")
    legacy.validateInterfaces(in: other)
    expect(legacy.wan == Config.automatic && legacy.lan == Config.automatic, "migrate defaults")
    expect(legacy.rules.isEmpty && legacy.customDNS == cable.gateway, "preserve rules and DNS")
    expect(other.resolved(legacy).lan == cable.id, "migration resolves screenshot")
    var customized = Config(wan: "en1", lan: "en0", interfaceVersion: nil)
    customized.validateInterfaces(in: twoReady)
    expect(customized.wan == "en1" && customized.lan == "en0", "preserve manual legacy pair")
    var stale = Config(wan: "en0", lan: "en9", interfaceVersion: nil)
    stale.validateInterfaces(in: other)
    expect(stale.wan == Config.automatic && stale.lan == Config.automatic, "wrong type and missing ID")
    var manual = Config(wan: "en0", lan: "en7")
    manual = try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(manual))
    manual.validateInterfaces(in: Snapshot(ports: [w, idle]))
    expect(manual.wan == w.id && manual.lan == l.id, "remember unplugged manual USB device")
    expect(legacy.policy == .useLAN, "old config defaults to LAN fallback")
    let reversed = Config(wan: "en0", lan: "en1", rules: [Rule(value: "10.0.0.0/8")])
    var restored = try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(reversed))
    restored.validateInterfaces(in: other)
    expect(restored == reversed, "manual reversed assignment survives refresh and reload")
    let reversePlan = try Plan(restored, other)
    expect(reversePlan.wan == cable && reversePlan.lan == hotspot, "reverse roles")
    expect(reversePlan.expected(Block("1.1.1.1")!) == cable.id, "ethernet internet")
    expect(reversePlan.expected(Block("10.77.1.1")!) == hotspot.id, "Wi-Fi LAN rule")
    expect(reversePlan.defaultDNS == cable.dns && reversePlan.servers == hotspot.dns, "reversed DNS")
    expect(reversePlan.entries(internet: true).last?.gateway == cable.gateway, "reversed gateway")
    expect(other.resolved(Config(wan: cable.id)).lan == hotspot.id, "auto LAN excludes pinned WAN")
    expect(other.resolved(Config(lan: hotspot.id)).wan == cable.id, "auto WAN excludes pinned LAN")
    expect((try? Plan(Config(wan: w.id, lan: w.id), sn)) == nil, "reject identical adapters")
    expect((try? Plan(reversed, Snapshot(ports: [cable]))) == nil, "LAN down always stops")
    for medium in [Medium.wifi, .ethernet] {
      var a = cable, b = hotspot
      a.medium = medium
      b.medium = medium
      let pair = Snapshot(ports: [a, b])
      let dual = try Plan(reversed, pair)
      expect(dual.wan == a && dual.lan == b, "two adapters of same type")
      expect(pair.resolved(Config(wan: a.id)).lan == b.id, "auto uses different LAN")
      expect(pair.resolved(Config(lan: b.id)).wan == a.id, "auto uses different WAN")
    }
    var noWAN = Snapshot(ports: [hotspot, l], primary: l.id)
    let fallback = try Plan(reversed, noWAN)
    expect(fallback.lanOnly && fallback.defaultDNS == hotspot.dns, "fallback uses selected Wi-Fi DNS")
    let fallbackRoutes = fallback.entries(internet: true)
    expect(fallbackRoutes.count == 2 && fallbackRoutes.allSatisfy {
      $0.device == hotspot.id && $0.gateway == hotspot.gateway
    }, "fallback overrides a third system interface")
    var stop = reversed
    stop.policy = .stop
    let sessionRequest = Request(config: stop, token: UUID(), pid: 100)
    let decoded = try JSONDecoder().decode(Request.self, from: JSONEncoder().encode(sessionRequest))
    expect(decoded.config.policy == .stop, "policy passed to helper")
    expect((try? Plan(stop, noWAN)) == nil, "stop when WAN unavailable")
    expect((try? Plan(stop, other)) != nil, "stop policy allows normal operation")
    var noDNS = cable
    noDNS.dns = []
    noWAN.ports.append(noDNS)
    expect((try? Plan(stop, noWAN)) == nil, "stop when DNS lost")
    expect(try Plan(reversed, noWAN).lanOnly, "missing WAN DNS falls back")
    noDNS.ip = hotspot.ip
    expect((try? Plan(reversed, Snapshot(ports: [noDNS, hotspot]))) == nil, "overlap even without DNS")
    var custom = reversed
    custom.customDNS = "10.88.1.1"
    expect(try Plan(custom, noWAN).defaultDNS == [custom.customDNS], "custom fallback DNS")
    custom.customDNS = "invalid"
    expect((try? Plan(custom, noWAN)) == nil, "reject invalid fallback DNS")
    expect((try? Plan(Config(lan: "en8"), multiple))?.lan == unknown, "manual unknown adapter")

    var cfg = Config()
    cfg.rules.append(Rule(value: "git.example.org"))
    cfg.rules.append(Rule(value: "10.55.1.1"))
    var plan = try Plan(cfg, sn)
    expect(plan.domains == ["git.example.org"], "domain list")
    expect(plan.local.count == 2, "DNS covered by network")
    try plan.include(Block("172.29.1.12")!)
    try plan.include(Block("172.29.1.12")!)
    expect(plan.local.count == 3, "dedup")
    try plan.include(Block("10.0.0.0/8")!)
    for ip in ["10.1.1.1", "192.168.127.7", "172.29.1.12", "192.168.218.50"] {
      expect(plan.expected(Block(ip)!) == "en7", ip)
    }
    for ip in ["10.159.50.135", "8.8.8.8", "202.1.1.1"] {
      expect(plan.expected(Block(ip)!) == "en0", ip)
    }
    expect((try? Plan(cfg, Snapshot(ports: [w]))) == nil, "offline")
    var bad = l
    bad.ip = "10.159.50.2"
    expect((try? Plan(cfg, Snapshot(ports: [w, bad]))) == nil, "overlap")
    cfg.rules.append(Rule(value: w.gateway))
    expect((try? Plan(cfg, sn)) == nil, "gateway collision")
    let routes = plan.entries(internet: true)
    expect(routes.suffix(2).map(\.block.value) == ["0.0.0.0/1", "128.0.0.0/1"], "internet halves")
    let alone = try Plan(Config(), Snapshot(ports: [l]))
    expect(alone.lanOnly, "ethernet alone")
    expect(alone.expected(Block("1.1.1.1")!) == "en7", "fallback")
    expect(alone.entries(internet: true).allSatisfy { $0.device == l.id }, "LAN owns fallback halves")
    let test = Fake()
    let session = Transaction(test)
    try session.apply(routes)
    // The helper drops its owned routes before changing the /1 gateways.
    try session.remove()
    try session.apply(alone.entries(internet: true))
    expect(test.current == Set(alone.entries(internet: true)), "replace split routes with fallback")
    var w2 = w
    w2.gateway = "10.159.50.1"
    let resumed = try Plan(Config(), Snapshot(ports: [l, w2]))
    try session.remove()
    try session.apply(resumed.entries(internet: true))
    expect(test.current.filter { $0.gateway == w2.gateway }.count == 2, "resume with new gateway")
    try session.remove()
    expect(test.current.isEmpty, "stop restores system routes")
    let backend = Fake()
    let tx = Transaction(backend)
    backend.current.insert(routes[0])
    try tx.apply(routes)
    expect(backend.current == Set(routes), "installed")
    expect(!tx.owned.contains(routes[0]), "existing preserved")
    try tx.apply(routes)
    expect(backend.writes == routes.count - 1, "idempotent")
    try tx.remove()
    expect(backend.current == Set([routes[0]]), "rolled back")
    backend.failAt = backend.writes + 3
    do {
      try tx.apply(routes)
      fatalError("expected failure")
    } catch { try tx.remove() }
    expect(backend.current == Set([routes[0]]), "partial rollback")
    let conflict = Entry(block: routes.last!.block, gateway: l.gateway, device: l.id)
    backend.current.insert(conflict)
    do {
      try tx.apply(routes)
      fatalError("conflict")
    } catch { try tx.remove() }
    expect(backend.current == Set([routes[0], conflict]), "preserve conflict")
    backend.current = []
    try tx.apply(routes)
    backend.current.remove(routes.last!)
    backend.current.insert(conflict)
    try tx.remove()
    expect(backend.current == Set([conflict]), "preserve replaced route")

    // The helper calls run() in a loop that never drains an autorelease pool. A descriptor
    // leaked per call exhausts the 256-fd limit, and later spawns then fail with EBADF.
    func openDescriptors() -> Int {
      (0..<getdtablesize()).filter { fcntl($0, F_GETFD) != -1 }.count
    }
    let descriptors = openDescriptors()
    for _ in 0..<8 { expect(try run("/bin/echo", ["x"]) == "x", "run returns output") }
    for _ in 0..<8 { expect((try? run("/usr/bin/false", [])) == nil, "run reports failure") }
    for _ in 0..<8 {
      expect((try? run("/nonexistent/xroute", [])) == nil, "run reports a missing command")
    }
    expect(openDescriptors() == descriptors, "run must not leak descriptors")
    do {
      _ = try run("/nonexistent/xroute", [])
      fatalError("expected failure")
    } catch { expect(error.localizedDescription.contains("/nonexistent/xroute"), "name the command") }

    var cap = rlimit()
    getrlimit(RLIMIT_NOFILE, &cap)
    let inherited = cap.rlim_cur
    let raised = min(4096, cap.rlim_max)
    cap.rlim_cur = min(256, cap.rlim_max)
    setrlimit(RLIMIT_NOFILE, &cap)
    expect(raiseDescriptorLimit() == raised, "raise the inherited descriptor limit")
    cap.rlim_cur = inherited
    setrlimit(RLIMIT_NOFILE, &cap)
    expect(raiseDescriptorLimit() == max(inherited, raised), "never lower a higher limit")
    print("PASS • \(n) checks")
  }
}
