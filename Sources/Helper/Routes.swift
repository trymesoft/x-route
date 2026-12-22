import Foundation
import SystemConfiguration

struct Entry: Hashable {
  let block: Block
  let gateway: String
  let device: String
  var args: [String] { block.routeArgs + [gateway] }

  // Read the kernel's exact, unscoped IPv4 routes, including both /1 halves.
  // A longest-prefix lookup alone cannot establish ownership for rollback.
  static func table() throws -> Set<Entry> {
    var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, AF_INET, NET_RT_DUMP, 0]
    var size = 0
    guard sysctl(&mib, 6, nil, &size, nil, 0) == 0 else { throw Problem(L("Could not read the routing table.")) }
    size += 16384
    var data = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 6, &data, &size, nil, 0) == 0 else { throw Problem(L("The routing table changed. Try again.")) }
    var result = Set<Entry>()
    var offset = 0
    let headerSize = MemoryLayout<rt_msghdr>.size
    while offset + headerSize <= size {
      let h = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: rt_msghdr.self) }
      let end = offset + Int(h.rtm_msglen)
      guard end > offset, end <= size else { break }
      var pos = offset + headerSize
      offset = end
      guard h.rtm_flags & (RTF_IFSCOPE | RTF_GATEWAY | RTF_WASCLONED) == RTF_GATEWAY else {
        continue
      }
      var values = [UInt32](repeating: 0, count: 3)
      for i in 0...2 where h.rtm_addrs & (1 << i) != 0 && pos < end {
        let len = Int(data[pos])
        guard pos + len <= end else { break }
        for n in 4..<8 where n < len {
          values[i] |= UInt32(data[pos + n]) << (8 * (7 - n))
        }
        pos += max(4, (len + 3) & ~3)
      }
      let bits = h.rtm_flags & RTF_HOST != 0 ? 32 : values[2].nonzeroBitCount
      var buffer = [CChar](repeating: 0, count: Int(IFNAMSIZ))
      guard let block = Block("\(Block.format(values[0]))/\(bits)"),
        if_indextoname(UInt32(h.rtm_index), &buffer) != nil
      else { continue }
      result.insert(
        Entry(block: block, gateway: Block.format(values[1]), device: String(cString: buffer)))
    }
    return result
  }
}

protocol Routing {
  func table() throws -> Set<Entry>
  func change(_ action: String, _ entry: Entry) throws
}
struct Kernel: Routing {
  func table() throws -> Set<Entry> { try Entry.table() }
  func change(_ action: String, _ entry: Entry) throws {
    let result = try run("/sbin/route", ["-n", action] + entry.args)
    if result.contains("File exists") || result.contains("not in table")
      || result.contains("writing to routing socket")
    {
      throw Problem(result)
    }
  }
}

final class Transaction {
  private let system: Routing
  private(set) var owned = [Entry]()
  init(_ backend: Routing = Kernel()) { system = backend }
  func apply(_ entries: [Entry]) throws {
    var existing = try system.table()
    for e in entries where !existing.contains(e) {
      guard !existing.contains(where: { $0.block == e.block }) else {
        throw Problem(L("An existing route uses %@. Routing stopped without overwriting it.", e.block.value))
      }
      try system.change("add", e)
      owned.append(e)
      existing.insert(e)
    }
    let verified = try system.table()
    guard Set(entries).isSubset(of: verified) else { throw Problem(L("Could not verify routes. Check your gateway or VPN.")) }
    try remove(except: Set(entries))
  }
  func remove(except keeping: Set<Entry> = []) throws {
    var failures: [String] = []
    for e in owned.reversed() where !keeping.contains(e) {
      do {
        if try system.table().contains(e) {
          try system.change("delete", e)
          if try system.table().contains(e) { throw Problem(L("A temporary route remains.")) }
        }
        owned.removeAll { $0 == e }
      } catch { failures.append(e.block.value) }
    }
    if !failures.isEmpty {
      throw Problem(L("Some temporary routes remain. Restart your Mac and try again. Affected routes: ") + failures.joined(separator: L(", ")))
    }
  }
}
extension Plan {
  func entries(internet: Bool) -> [Entry] {
    return local.map { Entry(block: $0, gateway: lan.gateway, device: lan.id) }
      + (internet
        ? Self.internet.map { Entry(block: $0, gateway: defaultPort.gateway, device: defaultPort.id) } : [])
  }
}
