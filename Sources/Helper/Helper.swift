import Foundation
import SystemConfiguration

@main struct Helper {
  static func main() {
    raiseDescriptorLimit()
    do {
      guard geteuid() == 0, CommandLine.arguments.count == 2,
        let data = Data(base64Encoded: CommandLine.arguments[1])
      else {
        throw Problem(L("Start routing from XRoute."))
      }
      let r = try JSONDecoder().decode(Request.self, from: data)
      AppLanguage.current = r.language ?? .system
      guard r.alive else { return }
      let lock = open("/var/run/com.local.xroute.lock", O_RDWR | O_CREAT | O_NOFOLLOW, 0o600)
      guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw Problem(L("Another session is running. Try again later.")) }
      defer { close(lock) }
      guard let store = SCDynamicStoreCreate(nil, "XRoute session" as CFString, nil, nil) else {
        throw Problem(L("Cannot access system network settings."))
      }
      try withExtendedLifetime(store) { try session(r, store) }
    } catch {
      FileHandle.standardError.write(Data(error.localizedDescription.utf8))
      exit(1)
    }
  }

  static func session(_ r: Request, _ store: SCDynamicStore) throws {
    var session = r
    var cfg: Config { session.config }
    guard cfg.rules.count <= 512,
      try cfg.active.allSatisfy({ try Rule.normalize($0.value) == $0.value })
    else {
      throw Problem(L("Invalid rule."))
    }
    let tx = Transaction()
    var exceptions = ProxyExceptions()
    var dnsKeys: [String] = []
    func addDNS(_ servers: [String], _ domains: [String], _ order: Int) throws {
      let key = "State:/Network/Service/\(UUID().uuidString)/DNS"
      let dict: [String: Any] = [
        "ServerAddresses": servers, "SupplementalMatchDomains": domains,
        "SupplementalMatchDomainsNoSearch": 1, "SearchOrder": order,
        "SupplementalMatchOrders": Array(repeating: order, count: domains.count),
      ]
      guard SCDynamicStoreAddTemporaryValue(store, key as CFString, dict as CFDictionary) else {
        throw Problem(L("Could not create temporary DNS settings."))
      }
      dnsKeys.append(key)
    }
    var published: (lanOnly: Bool, wan: String)?
    var current: Plan?
    var next = Date.distantPast
    func publish(_ lanOnly: Bool) throws {
      if published?.lanOnly == lanOnly && published?.wan == cfg.wan { return }
      let value = ["Active": true, "LANOnly": lanOnly, "WAN": cfg.wan] as CFDictionary
      let ok =
        published == nil
        ? SCDynamicStoreAddTemporaryValue(store, r.status as CFString, value)
        : SCDynamicStoreSetValue(store, r.status as CFString, value)
      guard ok else { throw Problem(L("Could not publish session status.")) }
      published = (lanOnly, cfg.wan)
    }
    func clearRoutes() throws {
      for key in dnsKeys { SCDynamicStoreRemoveValue(store, key as CFString) }
      dnsKeys.removeAll()
      try tx.remove()
      current = nil
      next = .distantPast
    }
    struct LinkChanged: Error {}
    func check(_ plan: Plan) throws {
      AppLanguage.current = r.language ?? .system
      guard r.alive else { throw CancellationError() }
      let snap = Snapshot.read()
      guard snap.port(cfg.wan) == plan.wan, snap.port(cfg.lan) == plan.lan,
        !snap.primary.hasPrefix("utun")
      else { throw LinkChanged() }
    }
    func reconfigure(_ base: Plan) throws {
      try check(base)
      let fresh = current == nil
      var plan = base
      var targets = Set(plan.servers)
      if !base.lanOnly {
        if fresh { try tx.apply(base.entries(internet: false)) }
        targets.formUnion(cfg.active.filter { $0.kind == .host }.map(\.value))
        for d in base.domains {
          try check(base)
          for ip in try resolve(d, servers: base.servers) {
            _ = try Rule.normalize(ip.ip)
            try plan.include(ip)
            targets.insert(ip.ip)
          }
        }
      }
      try check(base)
      try tx.apply(plan.entries(internet: true))
      for ip in ["1.1.1.1", "208.67.222.222"] + targets.sorted() {
        try check(base)
        let expected = plan.expected(Block(ip)!)
        guard try RouteInfo([ip]).device == expected else {
          throw Problem(L("%@ did not use %@ as expected. Check other routes or VPNs.", ip, expected))
        }
      }
      if fresh {
        if !plan.defaultDNS.isEmpty { try addDNS(plan.defaultDNS, [""], 10000) }
        if !plan.lanOnly && !plan.domains.isEmpty { try addDNS(plan.servers, plan.domains, 1000) }
        // A local proxy may reset its exclusions as the new DNS service appears.
        for _ in 0..<2 {
          Thread.sleep(forTimeInterval: 0.45)
          try check(base)
          try exceptions.update(cfg, restore: false)
        }
      }
      try check(base)
      try publish(base.lanOnly)
      current = base
      next = Date().addingTimeInterval(60)
    }
    func work() throws {
      while r.alive {
        let snap = Snapshot.read()
        session.bindMissingWAN(in: snap)
        if let last = current, last.wan != snap.port(cfg.wan) || last.lan != snap.port(cfg.lan) {
          try clearRoutes()
        }
        guard !snap.primary.hasPrefix("utun") else { throw Problem(L("A VPN took over the default route. Routing stopped.")) }
        if current == nil || Date() >= next {
          let base = try Plan(cfg, snap)
          do {
            try reconfigure(base)
          } catch {
            // Re-read the links if one disappears during DNS or route changes.
            let now = Snapshot.read()
            if error is LinkChanged || now.port(cfg.wan) != base.wan
              || now.port(cfg.lan) != base.lan
            {
              try clearRoutes()
            } else {
              throw error
            }
          }
        }
        Thread.sleep(forTimeInterval: 0.4)
      }
    }
    var failure: Error?
    do { try work() } catch is CancellationError {} catch { failure = error }
    SCDynamicStoreRemoveValue(store, r.status as CFString)
    for key in dnsKeys { SCDynamicStoreRemoveValue(store, key as CFString) }
    do { try exceptions.update(cfg, restore: true) } catch { failure = error }
    try tx.remove()
    if let failure { throw failure }
  }
}
