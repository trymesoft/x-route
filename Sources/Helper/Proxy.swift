import Foundation
import SystemConfiguration

// Limit the change to the two selected services and proxies on this Mac.
// Merge at both ends of the session to preserve edits by the user or proxy app.
struct ProxyExceptions {
  private var added: [String: Set<String>] = [:]
  static func merge(_ old: [String], _ targets: [String]) -> [String] {
    var seen = Set(old.map { $0.lowercased() })
    return old + targets.filter { seen.insert($0.lowercased()).inserted }
  }

  mutating func update(_ config: Config, restore: Bool) throws {
    if restore && added.isEmpty { return }
    let issue = Problem(restore ? L("Could not restore proxy exceptions. Check your network settings.") : L("Could not update proxy exceptions."))
    guard let prefs = SCPreferencesCreate(nil, "XRoute" as CFString, nil),
      SCPreferencesLock(prefs, true)
    else { throw issue }
    defer { SCPreferencesUnlock(prefs) }
    guard let services = SCNetworkServiceCopyAll(prefs) as? [SCNetworkService] else { throw issue }
    let order =
      (SCNetworkSetCopyCurrent(prefs).flatMap { SCNetworkSetGetServiceOrder($0) } as? [String])
      ?? []
    var changes: [String: Set<String>] = [:]
    for service in services {
      guard let id = SCNetworkServiceGetServiceID(service) as String?,
        let network = SCNetworkServiceGetInterface(service),
        let device = SCNetworkInterfaceGetBSDName(network) as String?,
        let proto = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies),
        var settings = SCNetworkProtocolGetConfiguration(proto) as? [String: Any]
      else { continue }
      let old = settings["ExceptionsList"] as? [String] ?? []
      let new: [String]
      if restore {
        guard let mine = added[id] else { continue }
        new = old.filter { !mine.contains($0) }
      } else {
        guard order.contains(id), [config.wan, config.lan].contains(device),
          ["HTTP", "HTTPS", "SOCKS"].contains(where: {
            settings[$0 + "Enable"] as? Int == 1 && settings[$0 + "Proxy"] as? String == "127.0.0.1"
          })
        else { continue }
        new = Self.merge(old, config.active.map(\.value))
      }
      if new == old { continue }
      changes[id] = Set(new).subtracting(old)
      settings["ExceptionsList"] = new.isEmpty ? nil : new
      guard SCNetworkProtocolSetConfiguration(proto, settings as CFDictionary) else { throw issue }
    }
    guard !changes.isEmpty else { return }
    guard SCPreferencesCommitChanges(prefs) else { throw issue }
    if !restore { added.merge(changes) { $0.union($1) } }
    guard SCPreferencesApplyChanges(prefs) else { throw issue }
  }
}
