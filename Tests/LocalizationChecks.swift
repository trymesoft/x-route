import Foundation

@main @MainActor struct LocalizationChecks {
  static func main() throws {
    for language in ["zh-Hans-CN", "zh-Hant-TW", "zh-HK"] {
      precondition(AppLanguage.system.resolved(preferred: [language]) == .chinese)
    }
    for languages in [[], ["fr", "zh"], ["en-US"]] {
      precondition(AppLanguage.system.resolved(preferred: languages) == .english)
    }
    let suite = "XRoute.Language." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let m = Model(preferences: defaults)
    precondition(m.language == .system)
    m.phase = .running
    let config = m.config
    m.language = .chinese
    precondition(Page.settings.title == "网络设置" && Phase.running.title == "分流已开启")
    precondition(L("Rules: %@   Enabled: %@", 12, 8) == "共 12 条规则，已启用 8 条")
    precondition(L("Could not run %@: %@", "%@", "X") == "无法执行 %@：X")
    precondition(Model(preferences: defaults).language == .chinese)
    let request = Request(config: Config(), token: UUID(), pid: getpid(), language: AppLanguage.current)
    let restored = try JSONDecoder().decode(Request.self, from: JSONEncoder().encode(request))
    precondition(restored.language == .chinese)
    var legacy = request
    legacy.language = nil
    let old = try JSONDecoder().decode(Request.self, from: JSONEncoder().encode(legacy))
    precondition(old.language == nil)
    m.language = .english
    precondition(m.phase == .running && m.config == config)
    precondition(Page.settings.title == "Settings" && Phase.running.title == "Routing on")
    precondition(Model(preferences: defaults).language == .english)
    m.language = .system
    precondition(AppLanguage.current == AppLanguage.system.resolved())

    let path = "Resources/zh-Hans.lproj/Localizable.strings"
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    let translations = try PropertyListDecoder().decode([String: String].self, from: data)
    var keys = Set(Page.allCases.map(\.rawValue))
    keys.formUnion([Phase.idle, .starting, .running, .lanOnly, .stopping].map(\.rawValue))
    keys.formUnion([Kind.net, .host, .domain].map(\.rawValue))
    let literal = try NSRegularExpression(pattern: #"\bL\("([^"]+)""#)
    for case let file as String in FileManager.default.enumerator(atPath: "Sources")!
      where file.hasSuffix(".swift") {
      let source = try String(contentsOfFile: "Sources/" + file, encoding: .utf8) as NSString
      for match in literal.matches(in: source as String, range: NSRange(location: 0, length: source.length)) {
        keys.insert(source.substring(with: match.range(at: 1)).replacingOccurrences(of: "\\n", with: "\n"))
      }
    }
    precondition(keys == Set(translations.keys), "Check keys: \(keys.symmetricDifference(translations.keys))")
    for (key, value) in translations {
      precondition(!value.isEmpty && key.components(separatedBy: "%@").count == value.components(separatedBy: "%@").count, key)
    }
    print("PASS • \(keys.count) translations, fallback, switching, persistence and helper compatibility")
  }
}
