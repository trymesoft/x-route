import Foundation

@main struct TrafficChecks {
  static func main() {
    let meter = TrafficMeter()
    let ids = ["en0", "en1", "en1", ""]
    var counters = ["en0": LinkBytes(down: 9_000_000_000, up: 100), "en1": LinkBytes()]
    func tick(_ time: Double) {
      meter.sample(ids, now: time) { counters[$0] }
    }
    tick(0)
    counters["en0"]!.down += 500
    tick(0.5)
    precondition(meter.rates["en0"]?.down == 1000 && meter.total == 0 && meter.duration == "—")
    meter.transition(from: .starting, to: .running, now: 1)
    tick(1)
    precondition(meter.rates.isEmpty && meter.total == 0)
    counters["en0"]!.down += 10_000
    counters["en1"]!.up = 1000
    tick(3)
    precondition(meter.total == 11_000 && meter.duration == "00:00:02")
    precondition(meter.rates["en0"]?.down == 5000 && meter.rates["en1"]?.up == 500)
    meter.transition(from: .running, to: .lanOnly, now: 4)
    counters["en0"] = nil
    counters["en1"] = LinkBytes(down: 1, up: 1)
    tick(4)
    precondition(meter.total == 11_000 && meter.rates.isEmpty && meter.switches == 1)
    counters["en0"] = LinkBytes(down: 12345, up: 100)
    counters["en1"]!.up += 100
    meter.transition(from: .lanOnly, to: .running, now: 5)
    tick(5)
    precondition(meter.total == 11_100 && meter.rates["en0"] == nil && meter.switches == 2)
    tick(3662)
    precondition(meter.duration == "01:01:01" && meter.rates.isEmpty)
    meter.transition(from: .running, to: .stopping, now: 3662)
    meter.transition(from: .starting, to: .lanOnly, now: 3663)
    tick(3663)
    precondition(meter.switches == 0 && meter.total == 0 && meter.elapsed == 0)
    precondition(LinkBytes.read("lo0") != nil && LinkBytes.read("xroute-missing") == nil)
    print("PASS • 64-bit counters, rates, resets, reconnect, elapsed time, totals and switches")
  }
}
