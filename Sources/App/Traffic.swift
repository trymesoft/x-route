import Darwin
import Foundation
import Observation

struct LinkBytes: Equatable {
  var down: UInt64 = 0
  var up: UInt64 = 0

  // Request one interface's 64-bit counters. The older getifaddrs counters wrap at 4 GB.
  static func read(_ name: String) -> LinkBytes? {
    let index = if_nametoindex(name)
    guard index != 0 else { return nil }
    var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, Int32(index)]
    var size = 0
    guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size >= MemoryLayout<if_msghdr2>.size
    else { return nil }
    var bytes = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 6, &bytes, &size, nil, 0) == 0, size >= MemoryLayout<if_msghdr2>.size
    else { return nil }
    let info = bytes.withUnsafeBytes { $0.loadUnaligned(as: if_msghdr2.self) }
    guard info.ifm_type == RTM_IFINFO2, info.ifm_index == index,
      info.ifm_msglen >= MemoryLayout<if_msghdr2>.size
    else { return nil }
    return LinkBytes(down: info.ifm_data.ifi_ibytes, up: info.ifm_data.ifi_obytes)
  }

  static func format(_ bytes: UInt64) -> String {
    var value = Double(bytes)
    for unit in ["B", "KB", "MB", "GB", "TB"] {
      if value < 1000 || unit == "TB" {
        return String(format: value < 100 && unit != "B" ? "%.1f %@" : "%.0f %@", value, unit)
      }
      value /= 1000
    }
    return "—"
  }
}

@Observable final class TrafficMeter {
  private(set) var rates: [String: LinkBytes] = [:]
  private(set) var total: UInt64 = 0
  private(set) var switches = 0
  private(set) var elapsed: Int?
  private var started: TimeInterval?
  private var previous: [String: LinkBytes] = [:]
  private var last: TimeInterval?

  var duration: String {
    guard let t = elapsed else { return "—" }
    return String(format: "%02d:%02d:%02d", t / 3600, (t / 60) % 60, t % 60)
  }

  func transition(from old: Phase, to new: Phase, now: TimeInterval) {
    if old.active && new.active {
      if old != new { switches += 1 }
    } else if old.active != new.active {
      started = new.active ? now : nil
      elapsed = new.active ? 0 : nil
      total = 0
      switches = 0
      last = nil
      rates = [:]
    }
  }

  func sample(_ ids: [String], now: TimeInterval, read: (String) -> LinkBytes? = LinkBytes.read) {
    let dt = last.map { now - $0 }
    if let dt, dt < 0.45 { return }
    var counters = [String: LinkBytes]()
    for id in Set(ids) where !id.isEmpty { counters[id] = read(id) }
    defer {
      previous = counters
      last = now
    }
    if let started { elapsed = Int(max(0, now - started)) }
    var next = [String: LinkBytes]()
    if let dt {
      for (id, bytes) in counters {
        guard let old = previous[id], bytes.down >= old.down, bytes.up >= old.up else { continue }
        let down = bytes.down - old.down
        let up = bytes.up - old.up
        if started != nil { total += down + up }
        // Don't present the average over a long pause as the live speed.
        if dt < 3 {
          next[id] = LinkBytes(down: UInt64(Double(down) / dt), up: UInt64(Double(up) / dt))
        }
      }
    }
    if next != rates { rates = next }
  }
}
