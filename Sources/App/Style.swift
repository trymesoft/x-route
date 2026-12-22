import SwiftUI

extension Color {
  init(_ hex: Int) {
    self.init(
      .sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
  // Resolve per view appearance, including changes while the window is open.
  static func adaptive(_ light: Int, _ dark: Int) -> Color {
    Color(
      nsColor: NSColor(name: nil) { appearance in
        let value = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        return NSColor(
          srgbRed: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255,
          blue: CGFloat(value & 255) / 255, alpha: 1)
      })
  }

  static let ink = adaptive(0x19253F, 0xEEF2FB)
  static let muted = adaptive(0x60708B, 0xACB8CF)
  static let accent = adaptive(0x2B56E5, 0x8EAFFF)
  static let primaryFill = adaptive(0x325EF8, 0x365FE5)
  static let teal = adaptive(0x007C6C, 0x53DEC3)
  static let warning = adaptive(0x995C08, 0xFFC570)
  static let errorText = adaptive(0xB32F37, 0xFF9292)
  static let back = adaptive(0xF7F8FA, 0x15171B)
  static let surface = adaptive(0xFFFFFF, 0x21242B)
  static let line = adaptive(0xE3E6EB, 0x363A42)
  static let subtleButton = adaptive(0xE9EEF7, 0x303B50)
  static let sidebarTop = adaptive(0xF0F2F5, 0x1C1F25)
  static let sidebarBottom = adaptive(0xEDF0F4, 0x191C22)
  static let sidebarLabel = adaptive(0x53637E, 0xBCC9E0)
  static let cardShadow = Color.black.opacity(0.035)
  static let heroShadow = Color.black.opacity(0.06)
  static let heroBlue = [
    adaptive(0x344C71, 0x24344E), adaptive(0x3C587F, 0x2A4061), adaptive(0x46678F, 0x345276),
  ]
  static let heroTeal = [
    adaptive(0x194F69, 0x153448), adaptive(0x155C72, 0x18465A), adaptive(0x137475, 0x175F64),
  ]
  static let heroButton = adaptive(0xFFFFFF, 0xDDEAFF)
  static let heroInk = adaptive(0x2B56E5, 0x163B9E)
}

private struct AppThemeKey: EnvironmentKey {
  static let defaultValue = AppTheme.system
}

extension EnvironmentValues {
  var appTheme: AppTheme {
    get { self[AppThemeKey.self] }
    set { self[AppThemeKey.self] = newValue }
  }
}

private struct ThemeInk: ShapeStyle {
  let override: Color?
  func resolve(in environment: EnvironmentValues) -> Color {
    override ?? environment.appTheme.ink
  }
}

private struct PanelBackground: ViewModifier {
  @Environment(\.appTheme) private var theme
  var field: Bool
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: field ? 8 : 12)
    content.background(field ? theme.canvas : theme.surface, in: shape)
      .overlay(shape.stroke(theme.line))
  }
}

extension View {
  func card(_ pad: CGFloat = 20) -> some View {
    padding(pad).modifier(PanelBackground(field: false))
      .shadow(color: Color.cardShadow, radius: 3, y: 1)
  }
  func type(_ size: CGFloat = 13, _ weight: Font.Weight = .regular, _ color: Color? = nil)
    -> some View
  {
    font(.system(size: size, weight: weight)).foregroundStyle(ThemeInk(override: color))
  }
  func mono(_ size: CGFloat = 13, _ color: Color? = nil) -> some View {
    font(.system(size: size, weight: .medium, design: .monospaced)).foregroundStyle(ThemeInk(override: color))
  }
  func field() -> some View {
    textFieldStyle(.plain).type(14).padding(.horizontal, 13).frame(height: 40)
      .modifier(PanelBackground(field: true))
  }
}
struct ActionStyle: ButtonStyle {
  @Environment(\.appTheme) private var theme
  var bg: Color?
  var fg: Color = .white
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.type(13, .semibold, fg).padding(.horizontal, 16).frame(height: 36)
      .background(bg ?? theme.fill, in: RoundedRectangle(cornerRadius: 8))
      .opacity(configuration.isPressed ? 0.72 : 1)
  }
}
struct Badge: View {
  let text: String, color: Color
  var body: some View {
    Text(text).type(11, .semibold, color).padding(.horizontal, 9).frame(height: 22)
      .background(color.opacity(0.09), in: Capsule())
  }
}
struct Tile: View {
  let icon: String, color: Color
  var size: CGFloat = 36
  var body: some View {
    Image(systemName: icon).type(size * 0.48, .semibold, color)
      .frame(width: size, height: size).background(
        color.opacity(0.095), in: RoundedRectangle(cornerRadius: size * 0.3))
  }
}

struct Mark: View {
  @Environment(\.appTheme) private var theme
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 11).fill(
        LinearGradient(
          colors: [theme.color(Color(0x52A2FF), matrix: 0x16BB78, neon: 0xF05CC9),
                   theme.color(Color(0x344DED), matrix: 0x04604A, neon: 0x6931C2)], startPoint: .topLeading,
          endPoint: .bottomTrailing))
      Canvas { ctx, s in
        ctx.scaleBy(x: s.width / 40, y: s.height / 40)
        for flip in [false, true] {
          var path = Path()
          path.move(to: .init(x: 9, y: flip ? 12 : 28))
          path.addCurve(
            to: .init(x: 30, y: flip ? 28 : 12), control1: .init(x: 19, y: flip ? 12 : 28),
            control2: .init(x: 21, y: flip ? 28 : 12))
          let color: Color = flip ? .white : theme.color(Color(0x82FFF1), matrix: 0x9BFFD6, neon: 0x8FF6FF)
          ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 3.7, lineCap: .round))
          ctx.fill(
            Path(ellipseIn: CGRect(x: 27, y: flip ? 24.7 : 8.7, width: 6.6, height: 6.6)),
            with: .color(color))
        }
      }
    }.frame(width: 38, height: 38)
  }
}

// The illustration stays sharp when the window moves between displays.
struct MapArt: View {
  @Environment(\.appTheme) private var theme
  let wan: Medium, lan: Medium
  let wanActive: Bool, lanActive: Bool
  var body: some View {
    ZStack {
      Canvas { ctx, s in
        for i in -6...18 {
          for sign in [-1.0, 1.0] {
            var path = Path()
            path.move(to: CGPoint(x: Double(i) * 42, y: 0))
            path.addLine(to: CGPoint(x: Double(i) * 42 + sign * 320, y: 170))
            ctx.stroke(path, with: .color(.white.opacity(0.045)), lineWidth: 0.8)
          }
        }
        for (x, y) in [
          (60, 117), (355, 98), (200, 22), (140, 147), (380, 25), (239, 123), (115, 43), (294, 157),
        ] {
          ctx.fill(
            Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)),
            with: .color(.white.opacity(0.55)))
        }
        for left in [true, false] {
          var line = Path()
          let x: Double = left ? 87 : 338
          line.move(to: CGPoint(x: x, y: left ? 54 : 60))
          line.addLine(to: CGPoint(x: x, y: 81))
          line.addQuadCurve(to: CGPoint(x: left ? 101 : 324, y: 94), control: CGPoint(x: x, y: 88))
          line.addLine(to: CGPoint(x: 213, y: 147))
          guard left ? wanActive : lanActive else {
            ctx.stroke(line, with: .color(.white.opacity(0.55)),
                       style: .init(lineWidth: 2, lineCap: .round, dash: [5, 6]))
            continue
          }
          let c: Color = left ? theme.color(Color(0xAAEFFF), matrix: 0xA5FFBB, neon: 0xFFB6F1)
            : theme.color(Color(0x66FFDB), matrix: 0x66FFDB, neon: 0x76F8FF)
          ctx.stroke(line, with: .color(c.opacity(0.17)), lineWidth: 7)
          ctx.stroke(line, with: .color(c), style: .init(lineWidth: 2.0, lineCap: .round))
          ctx.stroke(
            line, with: .color(.white), style: .init(lineWidth: 3, lineCap: .round, dash: [3, 30]))
        }
      }
      .mask(
        LinearGradient(
          stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.2)],
          startPoint: .leading, endPoint: .trailing))
      ForEach(0..<3, id: \.self) { i in
        let top = i == 2
        RoundedRectangle(cornerRadius: 19)
          .fill(
            LinearGradient(
              colors: top
                ? [
                  theme.color(.adaptive(0xFFFFFF, 0xDEEBFF), matrix: 0xE6FFF1, neon: 0xFFF0FC),
                  theme.color(.adaptive(0xD2EAFF, 0x9BC4FD), matrix: 0x86F2B6, neon: 0xE4ABFF),
                ]
                : [
                  theme.color(.adaptive(0x6EC8FF, 0x558CE8), matrix: 0x40D897, neon: 0xD675F1),
                  theme.color(.adaptive(0x5F7BFF, 0x3B5BCD), matrix: 0x087353, neon: 0x7332B5),
                ],
              startPoint: .topLeading, endPoint: .bottomTrailing)
          )
          .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.7), lineWidth: 1.4))
          .overlay {
            if top {
              Image(systemName: "arrow.triangle.branch")
                .type(39, .bold, theme.color(Color(0x325EF8), matrix: 0x08734F, neon: 0x7826AB))
                .rotationEffect(.degrees(-45))
            }
          }
          .frame(width: 98, height: 98).rotationEffect(.degrees(45)).scaleEffect(x: 1, y: 0.55)
          .shadow(color: theme.color(Color(0x0A259D), matrix: 0x012A20, neon: 0x25094A).opacity(0.39), radius: 5, y: 7)
          .position(x: 213, y: 114 - CGFloat(i) * 14)
      }
      ForEach(0..<2, id: \.self) { i in
        let isWAN = i == 0
        Image(systemName: (isWAN ? wan : lan).icon)
          .type(26, .semibold, .white).frame(width: 57, height: 52)
          .background(
            LinearGradient(
              colors: isWAN
                ? [
                  theme.color(Color(0x71C3FF), matrix: 0x44D68D, neon: 0xFA81D8),
                  theme.color(Color(0x3774FA), matrix: 0x08734F, neon: 0x9F36CF),
                ]
                : [
                  theme.color(Color(0x4CE6D0), matrix: 0x45D6C1, neon: 0x4FDFF5),
                  theme.color(Color(0x17B1BF), matrix: 0x067C71, neon: 0x3663CE),
                ],
              startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 16)
          )
          .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.68), lineWidth: 1.3))
          .shadow(color: theme.color(Color(0x142597), matrix: 0x012A20, neon: 0x25094A).opacity(0.3), radius: 8, y: 8)
          .saturation((isWAN ? wanActive : lanActive) ? 1 : 0.15)
          .rotationEffect(.degrees(isWAN ? -9 : 9))
          .position(x: isWAN ? 87 : 338, y: isWAN ? 53 : 48)
      }
    }.frame(width: 420, height: 170)
  }
}

extension AppTheme {
  fileprivate func color(_ standard: Color, matrix: Int, neon: Int) -> Color {
    switch self {
    case .matrix: Color(matrix)
    case .neon: Color(neon)
    default: standard
    }
  }

  var ink: Color { color(.ink, matrix: 0xE6FFF1, neon: 0xF9F1FF) }
  var muted: Color { color(.muted, matrix: 0xA1C7B6, neon: 0xC8B5DE) }
  var sidebarLabel: Color { color(.sidebarLabel, matrix: 0xB6DECB, neon: 0xDDC8F5) }
  var surface: Color { color(.surface, matrix: 0x0E291F, neon: 0x261A3C) }
  var line: Color { color(.line, matrix: 0x24533F, neon: 0x50356C) }
  var subtleButton: Color { color(.subtleButton, matrix: 0x1A4233, neon: 0x42295F) }
  var secondary: Color { color(.teal, matrix: 0x5CE5D3, neon: 0x65E6FF) }
  var bannerInk: Color { color(.heroInk, matrix: 0x053326, neon: 0x361346) }

  var fill: Color {
    switch self {
    case .matrix: Color(0x08734F)
    case .neon: Color(0x8240CA)
    default: .primaryFill
    }
  }
  var highlight: Color {
    switch self {
    case .matrix: Color(0x64FFAB)
    case .neon: Color(0xFF91E5)
    default: .accent
    }
  }
  var canvas: Color {
    switch self {
    case .matrix: Color(0x061711)
    case .neon: Color(0x160F29)
    default: .back
    }
  }
  var sidebar: [Color] {
    switch self {
    case .matrix: [Color(0x103629), Color(0x091E19)]
    case .neon: [Color(0x342052), Color(0x211630)]
    default: [.sidebarTop, .sidebarBottom]
    }
  }
  var bannerButton: Color {
    self == .matrix || self == .neon ? highlight : .heroButton
  }
  func banner(running: Bool) -> [Color] {
    switch self {
    case .matrix: [Color(0x053026), Color(running ? 0x00694D : 0x115342), Color(0x09875C)]
    case .neon: [Color(0x472079), Color(running ? 0x235BB2 : 0x7135C7), Color(0xCD388E)]
    default: running ? Color.heroTeal : Color.heroBlue
    }
  }
}
