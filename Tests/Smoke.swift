import Foundation

@main @MainActor struct Smoke {
  static func main() async throws {
    let model = Model()
    let snap = model.snapshot
    model.config = Config()
    let cfg = model.selectedConfig
    precondition(model.wan.medium == .wifi && model.lan.medium == .ethernet)
    let plan = try Plan(cfg, snap)
    print(
      "Interfaces:", plan.wan.id, plan.lan.id, "existing unscoped routes:", try Entry.table().count
    )
    model.toggle()
    guard case .preview = model.panel else { throw Problem("Preview failed") }
    model.panel = nil
    for ip in ["1.1.1.1"] + plan.servers {
      model.query = ip
      model.check()
      while model.checking { try await Task.sleep(nanoseconds: 20_000_000) }
      guard let r = model.results.first else { throw Problem(model.checkError) }
      print(r.id, "current", r.device, "expected", r.expected)
      precondition(r.expected == (ip == "1.1.1.1" ? cfg.wan : cfg.lan))
    }
    for entry in plan.entries(internet: true) {
      let output = try run("/sbin/route", ["-dntv", "get"] + entry.args)
      precondition(output.contains(entry.gateway) && output.contains("RTM_GET"))
    }
    print("PASS • read-only route queries and preview")
  }
}
