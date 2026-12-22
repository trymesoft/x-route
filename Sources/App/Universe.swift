import SwiftUI

// Keep the underlying page mounted, including unsaved settings and scroll position.
struct Universe: View {
  @ObservedObject var m: Model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("universePlanet") private var planet = Planet.earth
  @State private var summon = 0
  private let blue = Color(0x66BCFF), mint = Color(0x54F2CC), dim = Color(0x98ADCD)

  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let h = proxy.size.height
      let center = CGPoint(x: w / 2, y: h * 0.48)
      let span = min(w * 0.32, h * 0.55)
      let radius = min(span * 0.3, 124)
      ZStack {
        sky
        ForEach([true, false], id: \.self) { wan in
          let p = wan ? m.wan : m.lan
          let speed = p.ready ? m.traffic.rates[p.id] : nil
          let color = !p.ready ? dim : wan ? blue : mint
          let direction: CGFloat = wan ? -1 : 1
          ForEach([true, false], id: \.self) { receiving in
            Stream(
              color: color, connected: p.ready, receiving: receiving,
              speed: (receiving ? speed?.down : speed?.up) ?? 0, reduceMotion: reduceMotion
            )
            .frame(width: span, height: radius * 1.8)
            .scaleEffect(x: wan ? 1 : -1, y: 1)
            .position(x: center.x + direction * span / 2, y: center.y)
          }
          endpoint(p, wan: wan, color: color, speed: speed)
            .position(x: center.x + direction * span, y: center.y)
        }
        Globe(blue: blue, mint: mint, reduceMotion: reduceMotion, planet: planet)
          .frame(width: radius * 3.6, height: radius * 3.6)
          .overlay {
            PlanetWheel { step in planet = planet.shifted(step) }
              .frame(width: 2.6 * radius, height: 2.6 * radius)
          }
          .position(center)
        VStack(spacing: 9) {
          HStack(spacing: 12) {
            Button {
              planet = planet.shifted(-1)
            } label: {
              Image(systemName: "chevron.left").frame(width: 20, height: 22)
            }.accessibilityLabel(L("Previous planet"))
            Text(L("This Mac · ") + planet.title).type(15, .semibold, .white)
            Button {
              planet = planet.shifted(1)
            } label: {
              Image(systemName: "chevron.right").frame(width: 20, height: 22)
            }.accessibilityLabel(L("Next planet"))
          }.buttonStyle(.plain).type(12, .semibold, dim)
            .help(L("Scroll or swipe with two fingers on the planet to change its appearance"))
          HStack(spacing: 6) {
            Circle().fill(m.phase.active ? mint : dim).frame(width: 6, height: 6)
            Text(m.phase.title).type(12, .medium, dim)
          }
        }.position(x: center.x, y: center.y + radius + 58)
        VStack(spacing: 0) {
          HStack(spacing: 12) {
            Image(systemName: "sparkles").type(23, .medium, blue)
              .contentShape(Rectangle()).onTapGesture(count: 2) { summon += 1 }
            Text("XRoute Universe").font(.system(size: 24, weight: .bold, design: .rounded))
              .foregroundStyle(.white)
            Spacer()
            Button {
              m.showingUniverse = false
            } label: {
              HStack(spacing: 9) {
                Image(systemName: "arrow.left")
                Text(L("Back"))
                Text("esc").mono(11, dim).padding(.horizontal, 5).padding(.vertical, 2)
                  .overlay(RoundedRectangle(cornerRadius: 4).stroke(dim.opacity(0.45)))
              }.type(13, .medium, .white).padding(.horizontal, 13).frame(height: 34)
                .background(.white.opacity(0.08), in: Capsule())
            }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
          }
          Spacer()
          Rectangle().fill(dim.opacity(0.18)).frame(height: 1)
          HStack {
            Label(L("Live traffic"), systemImage: "waveform.path.ecg").type(13, .medium, dim)
            Spacer()
            stat(L("Duration"), m.traffic.duration)
            Spacer()
            stat(L("Total traffic"), m.phase.active ? LinkBytes.format(m.traffic.total) : "—")
            Spacer()
            stat(L("Switches"), m.phase.active ? L("%@", m.traffic.switches) : "—")
          }.padding(.top, 22)
        }.padding(.horizontal, 40).padding(.top, 48).padding(.bottom, 29)
        CatVisit(summon: summon, reduceMotion: reduceMotion)
      }
    }.background(Color(0x060C1C)).contentShape(Rectangle())
  }

  private func stat(_ title: String, _ value: String) -> some View {
    HStack(spacing: 10) {
      Text(title).type(12, .medium, dim)
      Text(value).mono(14, .white)
    }
  }

  private func endpoint(_ port: Port, wan: Bool, color: Color, speed: LinkBytes?) -> some View {
    ZStack {
      Circle().fill(Color(0x09172E)).frame(width: 78, height: 78)
      Circle().fill(color.opacity(0.1)).frame(width: 78, height: 78)
      Circle().stroke(color.opacity(0.78), lineWidth: 1.3).frame(width: 78, height: 78)
        .shadow(color: color, radius: 8)
      Circle().stroke(color.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
        .frame(width: 93, height: 93)
      Image(systemName: port.medium.icon).type(32, .medium, color)
        .shadow(color: color.opacity(0.6), radius: 9)
      VStack(spacing: 7) {
        Text(wan ? L("WAN") : L("LAN")).type(20, .semibold, .white)
        Text(port.displayName).type(13, .medium, color)
      }.offset(y: -96)
      VStack(spacing: 12) {
        Text(port.ready ? port.ip : L("Not ready")).mono(13, dim)
        HStack(spacing: 14) {
          ForEach([true, false], id: \.self) { down in
            HStack(spacing: 4) {
              Image(systemName: down ? "arrow.down" : "arrow.up").type(12, .bold, color)
              Text(speed.map { LinkBytes.format(down ? $0.down : $0.up) + "/s" } ?? "—")
                .mono(12, .white)
            }
          }
        }
      }.offset(y: 91)
    }.frame(width: 276, height: 260)
  }

  private var sky: some View {
    Canvas { ctx, size in
      let w = size.width
      let h = size.height
      let bounds = Path(CGRect(origin: .zero, size: size))
      for (x, y, color) in [(0.27, 0.36, Color(0x154DAC)), (0.77, 0.58, Color(0x006B76))] {
        ctx.fill(
          bounds,
          with: .radialGradient(
            Gradient(colors: [color.opacity(0.29), .clear]),
            center: CGPoint(x: x * w, y: y * h), startRadius: 0, endRadius: w * 0.48))
      }
      // Deterministic stars stay fixed across samples and resizes.
      for i in 1...340 {
        let x = (Double(i) * 0.754877666).truncatingRemainder(dividingBy: 1)
        let y = (Double(i) * 0.569840296).truncatingRemainder(dividingBy: 1)
        let r = i % 23 == 0 ? 1.3 : i % 5 == 0 ? 0.85 : 0.55
        let point = CGPoint(x: x * w, y: y * h)
        let c = i % 3 == 0 ? blue : Color.white
        ctx.fill(disk(point, r), with: .color(c.opacity(0.18 + r * 0.26)))
        if r > 1 { glow(&ctx, point, 7, c.opacity(0.35)) }
      }
    }.allowsHitTesting(false)
  }
}

private func disk(_ point: CGPoint, _ r: CGFloat) -> Path {
  Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
}

private func glow(_ ctx: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color) {
  ctx.fill(
    disk(p, r),
    with: .radialGradient(
      Gradient(colors: [color, .clear]), center: p, startRadius: 0, endRadius: r))
}

private struct Stream: View {
  let color: Color
  let connected, receiving: Bool
  let speed: UInt64
  let reduceMotion: Bool
  @State private var offset = 0.0
  @State private var since = Date.now

  // Log scaling keeps low traffic visible while preserving a smooth phase between samples.
  private func progress(_ date: Date, _ bytes: UInt64) -> Double {
    let velocity = min(1.45, log10(1 + Double(bytes)) * 0.16)
    return (offset + date.timeIntervalSince(since) * velocity).truncatingRemainder(dividingBy: 1)
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || speed == 0)) { tick in
      let t = reduceMotion ? 0.25 : progress(tick.date, speed)
      Canvas { ctx, size in
        let h = size.height
        func point(_ f: Double) -> CGPoint {
          let y = (receiving ? -1.0 : 1.0) * h * 0.31 * sin(.pi * f)
          return CGPoint(x: size.width * f, y: h / 2 + y)
        }
        var line = Path()
        line.move(to: point(0))
        for i in 1...48 { line.addLine(to: point(Double(i) / 48)) }
        if connected {
          ctx.stroke(line, with: .color(color.opacity(0.08)), lineWidth: 6)
        }
        ctx.stroke(
          line, with: .color(color.opacity(connected ? 0.58 : 0.32)),
          style: StrokeStyle(lineWidth: 1.1, dash: connected ? [] : [3, 6]))
        guard speed > 0, connected else { return }
        for i in 0..<3 {
          let f = (t + Double(i) / 3).truncatingRemainder(dividingBy: 1)
          let head = point(receiving ? f : 1 - f)
          glow(&ctx, head, 12, color.opacity(0.8))
          for j in 1...9 {
            let step = f - Double(j) * 0.009
            if step < 0 { break }
            let trail = point(receiving ? step : 1 - step)
            ctx.fill(disk(trail, 1.7), with: .color(color.opacity(1 - Double(j) / 10)))
          }
          ctx.fill(disk(head, 2.6), with: .color(.white))
        }
      }
    }
    .onChange(of: speed) { previous, _ in
      let now = Date.now
      offset = progress(now, previous)
      since = now
    }
  }
}

enum Planet: String, CaseIterable {
  case earth, mars, saturn, blackHole
  var title: String {
    switch self {
    case .earth: L("Earth")
    case .mars: L("Mars")
    case .saturn: L("Saturn")
    case .blackHole: L("Black Hole")
    }
  }
  func shifted(_ step: Int) -> Planet {
    let all = Self.allCases
    return all[(all.firstIndex(of: self)! + step + all.count) % all.count]
  }
}

// Handle scrolling only above the planet, ignoring the trackpad's inertial tail.
private struct PlanetWheel: NSViewRepresentable {
  let change: (Int) -> Void
  func makeNSView(context: Context) -> Wheel { Wheel() }
  func updateNSView(_ view: Wheel, context: Context) { view.change = change }
  final class Wheel: NSView {
    var change: ((Int) -> Void)?
    private var delta = 0.0
    private var last = -Double.infinity
    private var changed = false
    override func scrollWheel(with event: NSEvent) {
      guard event.momentumPhase.isEmpty else { return }
      if event.phase.contains(.began) || event.timestamp - last > 0.22 {
        delta = 0
        changed = false
      }
      last = event.timestamp
      guard !changed else { return }
      delta += event.scrollingDeltaY
      guard abs(delta) >= (event.hasPreciseScrollingDeltas ? 12 : 0.1) else { return }
      changed = true
      change?(delta < 0 ? 1 : -1)
    }
  }
}

private struct Globe: View {
  let blue, mint: Color
  let reduceMotion: Bool
  let planet: Planet
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { tick in
      let time = reduceMotion ? 0 : tick.date.timeIntervalSinceReferenceDate
      Canvas { ctx, size in
        let r = size.width / 2
        ctx.translateBy(x: r, y: r)
        ctx.scaleBy(x: r / 180, y: r / 180)
        switch planet {
        case .mars:
          drawMars(&ctx, time)
          return
        case .saturn:
          drawSaturn(&ctx, time)
          return
        case .blackHole:
          drawBlackHole(&ctx, time)
          return
        case .earth: break
        }
        glow(&ctx, .zero, 175, blue.opacity(0.56))
        for i in 0..<3 {
          let a = Double(i) * 0.9 - 0.9
          let orbit = Path(ellipseIn: CGRect(x: -152, y: -72, width: 304, height: 144))
          let color = i == 0 ? mint : blue
          var ring = ctx
          ring.rotate(by: .radians(a))
          ring.stroke(orbit, with: .color(color.opacity(0.38)), lineWidth: 0.9)
          let angle = time * (0.3 + Double(i) * 0.07) + Double(i) * 2
          let p = CGPoint(x: 152 * cos(angle), y: 72 * sin(angle))
          glow(&ring, p, 11, color)
          ring.fill(disk(p, 2.6), with: .color(.white))
        }
        let sphere = disk(.zero, 100)
        ctx.fill(
          sphere,
          with: .radialGradient(
            Gradient(colors: [Color(0x234F97), Color(0x0A1D43), Color(0x166375)]),
            center: CGPoint(x: -22, y: -22), startRadius: 0, endRadius: 132))
        ctx.stroke(sphere, with: .color(blue.opacity(0.94)), lineWidth: 1.5)
        // Project a tilted latitude/longitude grid onto the visible hemisphere.
        var grid = Path()
        for i in -7...7 {
          let y = Double(i) * 12.5
          let x = sqrt(10000 - y * y)
          grid.move(to: CGPoint(x: -x, y: y))
          grid.addLine(to: CGPoint(x: x, y: y))
        }
        for i in 0..<16 {
          let angle = Double(i) * .pi / 16 + (time * 0.09).truncatingRemainder(dividingBy: .pi / 16)
          let x = 100 * cos(angle)
          grid.move(to: CGPoint(x: 0, y: -100))
          grid.addCurve(
            to: CGPoint(x: x, y: 0), control1: CGPoint(x: x * 0.552, y: -100),
            control2: CGPoint(x: x, y: -55.2))
          grid.addCurve(
            to: CGPoint(x: 0, y: 100), control1: CGPoint(x: x, y: 55.2),
            control2: CGPoint(x: x * 0.552, y: 100))
        }
        ctx.rotate(by: .degrees(-18))
        ctx.stroke(grid, with: .color(blue.opacity(0.25)), lineWidth: 0.8)
      }
    }
    .overlay {
      if planet == .earth {
        Image(nsImage: Phase.running.menuImage()).resizable().scaledToFit()
          .foregroundStyle(.white).scaleEffect(0.22)
          .shadow(color: blue, radius: 12)
      }
    }
  }
}

// Scene coordinates span -180...180, with the planet at the origin.
private func drawMars(_ ctx: inout GraphicsContext, _ time: Double) {
  let rim = Color(0xFF936A)
  glow(&ctx, .zero, 170, Color(0xFF532B).opacity(0.78))
  let sphere = disk(.zero, 99)
  ctx.fill(sphere, with: .color(Color(0xD65A32)))
  ctx.stroke(sphere, with: .color(rim), lineWidth: 2)
  ctx.clip(to: sphere)
  ctx.rotate(by: .degrees(19))
  // Orthographic projection compresses craters as they approach the limb.
  for i in 0..<96 {
    let y = 92 * sin(Double(i) * 1.731)
    let longitude = Double(i) * 2.39996 + time * 0.09
    let z = cos(longitude)
    guard z > 0 else { continue }
    let x = sqrt(9801 - y * y) * sin(longitude)
    let r = 1.5 + Double(i % 11) * 1.3
    let spot = CGRect(x: x - r * z, y: y - r * 0.7, width: 2 * r * z, height: r * 1.4)
    ctx.fill(Path(ellipseIn: spot), with: .color(Color(0x702821).opacity(0.25)))
    ctx.stroke(Path(ellipseIn: spot), with: .color(rim.opacity(0.45)), lineWidth: 0.9)
  }
  for i in -3...3 {
    var ravine = Path()
    let y = Double(i) * 1.6
    ravine.move(to: CGPoint(x: -83, y: 16 + y))
    ravine.addCurve(
      to: CGPoint(x: 58, y: 5 + y), control1: CGPoint(x: -45, y: -3 + y * 2),
      control2: CGPoint(x: 12, y: 25 - y))
    ctx.stroke(ravine, with: .color(Color(0x672221).opacity(0.46)), lineWidth: 1.8)
  }
  ctx.fill(
    Path(ellipseIn: CGRect(x: -46, y: -110, width: 92, height: 22)), with: .color(Color(0xFFEAD4)))
  ctx.fill(
    sphere,
    with: .radialGradient(
      Gradient(colors: [
        Color(0xFFD493).opacity(0.55), .clear,
        Color(0x3B1126).opacity(0.92), Color(0x130D24),
      ]), center: CGPoint(x: -39, y: -30), startRadius: 0, endRadius: 148))
}

private func drawSaturn(_ ctx: inout GraphicsContext, _ time: Double) {
  let gold = Color(0xFFD793)
  glow(&ctx, .zero, 162, gold.opacity(0.53))
  ctx.rotate(by: .degrees(-19))
  func rings(_ context: inout GraphicsContext, front: Bool) {
    var ring = context
    ring.clip(to: Path(CGRect(x: -180, y: front ? 0 : -90, width: 360, height: 90)))
    for (r, width, alpha) in [
      (111.0, 8.0, 0.28), (124, 14, 0.86), (135, 5, 0.65), (145, 3, 0.92), (153, 8, 0.36),
      (161, 1.4, 0.8),
    ] {
      let ellipse = Path(ellipseIn: CGRect(x: -r, y: -r * 0.24, width: 2 * r, height: 0.48 * r))
      ring.stroke(ellipse, with: .color(gold.opacity(alpha)), lineWidth: width * 0.64)
    }
    let a = time * 0.37
    let moon = CGPoint(x: 169 * cos(a), y: 41 * sin(a))
    glow(&ring, moon, 10, gold)
    ring.fill(disk(moon, 3.2), with: .color(.white))
  }
  rings(&ctx, front: false)
  let planet = disk(.zero, 83)
  var body = ctx
  body.clip(to: planet)
  body.fill(planet, with: .color(Color(0xDE965F)))
  for y in stride(from: -84.0, through: 86, by: 3) {
    var band = Path()
    band.move(to: CGPoint(x: -85, y: y))
    band.addQuadCurve(to: CGPoint(x: 85, y: y), control: CGPoint(x: 0, y: y + 26))
    let color = sin(y * 0.14) > 0 ? Color(0xFFF4C7) : Color(0x9D5342)
    body.stroke(band, with: .color(color.opacity(0.36 + sin(y) * 0.16)), lineWidth: 3.2)
  }
  body.fill(
    planet,
    with: .radialGradient(
      Gradient(colors: [Color(0xFFF3C8), .clear, Color(0x2E1332).opacity(0.95)]),
      center: CGPoint(x: -30, y: -48), startRadius: 0, endRadius: 133))
  ctx.stroke(planet, with: .color(gold.opacity(0.65)), lineWidth: 1.2)
  rings(&ctx, front: true)
}

private func drawBlackHole(_ ctx: inout GraphicsContext, _ time: Double) {
  let violet = Color(0x9655FF)
  let hot = Color(0xFF9CB8)
  glow(&ctx, .zero, 178, violet)
  ctx.rotate(by: .degrees(-13))
  for i in 0..<13 {
    let r = 68 + Double(i) * 2.2
    ctx.stroke(disk(.zero, r), with: .color(hot.opacity(0.54 - Double(i) * 0.04)), lineWidth: 3)
  }
  ctx.fill(disk(.zero, 67), with: .color(Color(0x02020A)))
  ctx.stroke(disk(.zero, 67), with: .color(.white), lineWidth: 2)
  // The far side of the disk disappears behind the black hole.
  var mask = Path(CGRect(x: -180, y: -180, width: 360, height: 360))
  mask.move(to: CGPoint(x: -67, y: 0))
  mask.addArc(
    center: .zero, radius: 67, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
  mask.closeSubpath()
  ctx.clip(to: mask, style: FillStyle(eoFill: true))
  for i in 0..<26 {
    let r = 86 + Double(i) * 3.35
    let height = 14 + Double(i) * 0.94
    let ellipse = Path(ellipseIn: CGRect(x: -r, y: -height, width: 2 * r, height: 2 * height))
    let shade = GraphicsContext.Shading.linearGradient(
      Gradient(colors: [violet, hot, .white, hot, violet]), startPoint: CGPoint(x: -r, y: 0),
      endPoint: CGPoint(x: r, y: 0))
    var layer = ctx
    layer.opacity = 1 - Double(i) / 27
    layer.stroke(ellipse, with: shade, lineWidth: 1.6)
    let a = time * (1.7 - Double(i) * 0.04) + Double(i) * 12.73
    let point = CGPoint(x: r * cos(a), y: height * sin(a))
    glow(&layer, point, 8, hot)
    layer.fill(disk(point, 1.25), with: .color(.white))
  }
}
