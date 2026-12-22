import Foundation
import os

enum AppLanguage: String, CaseIterable, Codable {
  case system, english = "en", chinese = "zh-Hans"

  var title: String {
    switch self {
    case .system: L("Follow System")
    case .english: "English"
    case .chinese: "简体中文"
    }
  }

  func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
    guard self == .system else { return self }
    return Locale.Language(identifier: preferred.first ?? "en").languageCode == "zh"
      ? .chinese : .english
  }

  // Route checks run off the main thread. Store only a resolved language here.
  private static let selection = OSAllocatedUnfairLock(initialState: AppLanguage.system.resolved())
  static var current: AppLanguage {
    get { selection.withLock { $0 } }
    set {
      let language = newValue.resolved()
      selection.withLock { $0 = language }
    }
  }

  static let chineseBundle: Bundle? = {
    let directory = Bundle.main.executableURL!.deletingLastPathComponent()
    // The app and its standalone helper share the signed bundle's resources.
    let resources = ["Helpers", "MacOS"].contains(directory.lastPathComponent)
      ? directory.deletingLastPathComponent().appendingPathComponent("Resources")
      : directory
    return Bundle(url: resources.appendingPathComponent("zh-Hans.lproj"))
  }()
}

// English is the fallback. Substitute values once, without interpreting user input as a format.
func L(_ english: String, _ values: Any...) -> String {
  let text = AppLanguage.current == .chinese
    ? AppLanguage.chineseBundle?.localizedString(forKey: english, value: english, table: nil) ?? english
    : english
  guard !values.isEmpty else { return text }
  let parts = text.components(separatedBy: "%@")
  precondition(parts.count == values.count + 1)
  return zip(parts, values).map { $0 + String(describing: $1) }.joined() + parts.last!
}
