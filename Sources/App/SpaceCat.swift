import SwiftUI

struct CatVisit: View {
  let summon: Int
  let reduceMotion: Bool
  @State private var arrival: Date?
  @State private var reverse = false
  @State private var flipStart = Date.distantPast
  @State private var happy = false

  var body: some View {
    GeometryReader { proxy in
      if let arrival {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { tick in
          let t = reduceMotion ? 0 : max(0, tick.date.timeIntervalSince(arrival))
          let travel = min(1, t / 17)
          let x = (proxy.size.width + 128) * travel - 64
          let y = proxy.size.height * 0.206 + 11 * sin(t * 1.2)
          let flip =
            reduceMotion ? 1 : min(1, max(0, tick.date.timeIntervalSince(flipStart) / 0.78))
          Button {
            if reduceMotion {
              happy.toggle()
            } else if flip >= 1 {
              flipStart = .now
            }
          } label: {
            SpaceCat(time: t, happy: happy)
              .frame(width: 90, height: 90)
              .rotationEffect(.degrees(360 * flip * flip * (3 - 2 * flip)))
              .rotationEffect(.degrees(-12 + 8 * sin(t * 1.35)))
              .scaleEffect(x: reverse ? -1 : 1, y: 1)
              .contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel(L("Space Cat"))
            .position(
              x: reduceMotion ? proxy.size.width * 0.7 : reverse ? proxy.size.width - x : x, y: y)
        }
      }
    }
    .task(id: summon) {
      // No frame timer while the cat is offscreen. A manual visit starts immediately.
      arrival = nil
      if summon == 0 { try? await Task.sleep(for: .seconds(Double.random(in: 7...24))) }
      while !Task.isCancelled {
        reverse = Bool.random()
        flipStart = .distantPast
        happy = false
        arrival = .now
        try? await Task.sleep(for: .seconds(17))
        guard !Task.isCancelled else { return }
        arrival = nil
        try? await Task.sleep(for: .seconds(Double.random(in: 55...115)))
      }
    }
  }
}

struct SpaceCat: View {
  let time: Double
  let happy: Bool

  var body: some View {
    Canvas { ctx, size in
      ctx.scaleBy(x: size.width / 100, y: size.height / 100)
      let navy = Color(0x142343)
      let frost = Color(0xC1DFF9)
      let aqua = Color(0x61FCE0)
      let ginger = Color(0xFFAA49)
      let stripe = Color(0xD6642B)
      let cream = Color(0xFFF1D9)
      func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
      }
      func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ color: Color) {
        ctx.fill(
          Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r),
          with: .color(color))
      }
      func line(_ path: Path, _ width: Double, _ color: Color) {
        ctx.stroke(
          path, with: .color(color),
          style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
      }
      func triangle(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x - w / 2, y: y + h))
        p.addLine(to: CGPoint(x: x + w / 2, y: y + h))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
      }
      let wave = sin(time * 3.1)
      var tail = Path()
      tail.move(to: CGPoint(x: 41, y: 70))
      tail.addCurve(
        to: CGPoint(x: 12, y: 57 + wave * 6), control1: CGPoint(x: 11, y: 88),
        control2: CGPoint(x: 3, y: 62))
      line(tail, 10, navy)
      line(tail, 7, ginger)
      oval(8, 53 + wave * 6, 8, 8, cream)
      box(25, 47, 21, 27, 6, Color(0x598AD4))
      box(25, 55, 5, 11, 2, aqua)
      // Floating boots and waving mittens
      for side in [-1.0, 1.0] {
        let foot = 46 + side * 11
        let y = 74 + side * wave * 3
        box(foot - 7, y - 6, 14, 21, 7, frost)
        box(foot - 8, y + 5, 18, 10, 5, .white)
        box(foot - 7, y + 12, 16, 3, 1.5, Color(0x6D9DE0))
        var arm = Path()
        arm.move(to: CGPoint(x: 49 + side * 12, y: 59))
        let paw = CGPoint(x: 50 + side * 26, y: side > 0 ? 53 + wave * 5 : 66)
        arm.addLine(to: paw)
        line(arm, 12, frost)
        oval(paw.x - 6, paw.y - 6, 12, 12, .white)
        oval(paw.x - 2, paw.y - 2, 5, 5, Color(0xFF9F9B))
      }
      box(33, 49, 34, 31, 12, frost)
      box(36, 52, 28, 23, 9, .white)
      box(40, 60, 20, 11, 3, navy)
      oval(43, 63, 5, 5, aqua)
      box(51, 63, 6, 2, 1, ginger)
      box(51, 66, 6, 2, 1, frost)
      // Helmet, ear pads and a tabby behind the glass
      box(17, 28, 67, 18, 6, Color(0x769CD0))
      box(18, 31, 65, 10, 4, aqua)
      oval(20, 4, 60, 56, frost)
      oval(22, 5, 56, 51, .white)
      oval(24, 7, 52, 48, Color(0x153555))
      oval(26, 9, 48, 44, Color(0x266688))
      for x in [37.0, 63.0] {
        triangle(x, 15, 16, 18, ginger)
        triangle(x, 20, 9, 10, Color(0xFF8C80))
      }
      oval(29, 22, 42, 30, ginger)
      for x in [44.0, 50, 56] { box(x - 1.5, 23, 3, x == 50 ? 7 : 4, 1.5, stripe) }
      oval(35, 38, 30, 14, cream)
      for x in [40.5, 59.5] {
        if happy || time.truncatingRemainder(dividingBy: 4.2) > 4.02 {
          var eye = Path()
          eye.move(to: CGPoint(x: x - 3, y: 37))
          eye.addQuadCurve(to: CGPoint(x: x + 3, y: 37), control: CGPoint(x: x, y: 32))
          line(eye, 2, navy)
        } else {
          oval(x - 3, 32, 6, 8, navy)
          oval(x - 2, 33, 2.5, 2.5, .white)
        }
        oval(50 + (x - 50) * 1.42 - 3, 40, 6, 3, Color(0xFF8984))
      }
      triangle(50, 43, 6, -4, navy)
      var mouth = Path()
      mouth.move(to: CGPoint(x: 45, y: 43))
      for x in [45.0, 50] {
        mouth.addQuadCurve(to: CGPoint(x: x + 5, y: 43), control: CGPoint(x: x + 2.5, y: 47))
      }
      line(mouth, 1.4, navy)
      var shine = Path()
      shine.move(to: CGPoint(x: 38, y: 15))
      shine.addQuadCurve(to: CGPoint(x: 56, y: 11), control: CGPoint(x: 45, y: 10))
      line(shine, 3, .white.opacity(0.68))
    }
  }
}

struct SidebarCat: View {
  @ObservedObject var m: Model
  let summon: Int
  @State private var lastSummon: Int
  @State private var invited = false
  @State private var bites = 0

  init(m: Model, summon: Int) {
    self.m = m
    self.summon = summon
    _lastSummon = State(initialValue: summon)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.controlActiveState) private var activity
  @State private var visiting = false
  @State private var nearby = false

  var body: some View {
    let visible = visiting && !nearby && !invited
    ZStack(alignment: .trailing) {
      Color.clear
      if invited {
        Button {
          bites += 1
          m.feedCat()
        } label: {
          VStack(spacing: 1) {
            SpaceCat(time: Double(bites) * 0.5, happy: bites > 0)
              .frame(width: 76, height: 76)
              .overlay(alignment: .topTrailing) {
                Image(systemName: bites > 0 ? "heart.fill" : "fish.fill")
                  .foregroundStyle(bites > 0 ? Color.pink : m.theme.highlight)
                  .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? 0 : bites)
              }
            Text(bites == 0 ? L("Feed") : m.treats == 3 ? L("Purr…") : L("Bond  %@/3", m.treats))
              .type(12, .medium, m.theme.highlight)
          }.frame(width: 94).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(L("Feed the space cat"))
      }
      SpaceCat(time: 0, happy: false)
        .allowsHitTesting(false)
        .frame(width: 76, height: 76)
        .rotationEffect(.degrees(-70))
        .offset(x: visible ? 25 : 84)
        .opacity(visible ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: visible ? 0.42 : 0.14), value: visible)
    }
    .frame(width: 94, height: 106).clipped().offset(x: 15)
    .contentShape(Rectangle())
    .onHover { inside in
      nearby = inside
      if inside { visiting = false }
    }
    .accessibilityHidden(!invited)
    .task(id: summon) {
      guard summon != lastSummon else { return }
      lastSummon = summon
      bites = 0
      invited = true
      do {
        try await Task.sleep(for: .seconds(15))
        invited = false
      } catch { return }
    }
    .task(id: activity) {
      visiting = false
      guard activity != .inactive else { return }
      do {
        try await Task.sleep(for: .seconds(Double.random(in: 6...15)))
        while !Task.isCancelled {
          visiting = !nearby
          try await Task.sleep(for: .seconds(7))
          visiting = false
          try await Task.sleep(for: .seconds(Double.random(in: 60...120)))
        }
      } catch { return }
    }
  }
}
