import Foundation
import KopfkapitalCore
import SwiftUI

// Maskottchen „Taler“, Münze und Symbole. Die Formen stammen aus den SVGs der Web-Version.
// Gezeichnet wird nur, wenn sich Stimmung oder Größe ändern: Feste Pfade werden einmal gelesen,
// Bewegung (Atmen, Blinzeln, Hüpfen) entsteht über Transformationen der fertigen Ebenen.

/// Liest einfache SVG-Pfade (M, L, H, V, Q, Z – groß und klein).
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var tokens: [String] = []
        var num = ""
        func flush() {
            if !num.isEmpty { tokens.append(num); num = "" }
        }
        for ch in d {
            if ch.isLetter {
                flush()
                tokens.append(String(ch))
            } else if ch == "-" {
                if let last = num.last, last == "e" || last == "E" { num.append(ch) } else { flush(); num.append(ch) }
            } else if ch == "." {
                if num.contains(".") { flush() }
                num.append(ch)
            } else if ch.isNumber {
                num.append(ch)
            } else {
                flush()
            }
        }
        flush()

        var p = Path()
        var cur = CGPoint.zero
        var start = CGPoint.zero
        var cmd: Character = "M"
        var i = 0
        func next() -> CGFloat {
            defer { i += 1 }
            return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0
        }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter {
                cmd = c
                i += 1
                if cmd == "Z" || cmd == "z" {
                    p.closeSubpath()
                    cur = start
                    continue
                }
            }
            let rel = cmd.isLowercase
            switch cmd {
            case "M", "m":
                let x = next(), y = next()
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                p.move(to: cur)
                start = cur
                cmd = rel ? "l" : "L" // weitere Paare sind Linien
            case "L", "l":
                let x = next(), y = next()
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                p.addLine(to: cur)
            case "H", "h":
                let x = next()
                cur = CGPoint(x: rel ? cur.x + x : x, y: cur.y)
                p.addLine(to: cur)
            case "V", "v":
                let y = next()
                cur = CGPoint(x: cur.x, y: rel ? cur.y + y : y)
                p.addLine(to: cur)
            case "Q", "q":
                let cx = next(), cy = next(), x = next(), y = next()
                let c = rel ? CGPoint(x: cur.x + cx, y: cur.y + cy) : CGPoint(x: cx, y: cy)
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                p.addQuadCurve(to: cur, control: c)
            default:
                i += 1
            }
        }
        return p
    }
}

/// Das Maskottchen: eine Goldmünze mit Gesicht.
/// Die große Figur atmet nach dem Erscheinen und nach jedem Stimmungswechsel ein paarmal, blinzelt noch etwa eine halbe
/// Minute ab und zu und steht dann still. Freut sie sich, hüpft sie kurz; Stimmungen blenden weich über.
/// Die Mini-Variante (Kopfzeile) bleibt unbewegt, ebenso alles bei „Bewegung reduzieren“ und im Vorführmodus.
/// Bewegung ist rein optisch: Der belegte Platz bleibt immer `size` × `size`.
struct Taler: View {
    enum Mood: Int { case happy, cheer, think, sad }

    var mood: Mood
    var size: CGFloat
    /// Nur der Kopf (ohne Arme und Beine)
    var mini: Bool
    /// Blinzeln, Atmen und Hüpfen erlauben (z. B. `false` für gesperrte Einheiten im Lernpfad)
    var animated: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Zählt die Freudensprünge (siehe `TalerHop`)
    @State private var hops = 0

    init(mood: Mood = .happy, size: CGFloat = 96, mini: Bool = false, animated: Bool = true) {
        self.mood = mood
        self.size = size
        self.mini = mini
        self.animated = animated
    }

    /// Klein (in den Aufgaben) atmet Taler nicht: Die ein, zwei Punkte sieht kaum jemand, aber das Bild käme beim
    /// Überlegen nie zur Ruhe.
    private var breathes: Bool { animated && size >= 80 }

    var body: some View {
        Group {
            if mini {
                TalerArt(layer: .mini, mood: mood)
            } else {
                figure
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Große Figur: Schatten bleibt am Boden, darüber Arme, Münzkörper, Gesicht und Augen als eigene Ebenen
    private var figure: some View {
        let s: CGFloat = size / 140
        let jump = CGFloat(hops)
        return ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.1))
                .frame(width: 64 * s, height: 9 * s)
                .modifier(TalerHop(count: jump, lift: 0, shrink: 0.3))
                .position(x: 70 * s, y: 133 * s)
            IdleBreath(restart: mood.rawValue, active: breathes) { up in
                layers
                    .scaleEffect(x: up ? 0.985 : 1, y: up ? 1.025 : 1, anchor: UnitPoint(x: 0.5, y: 0.92))
            }
            .modifier(TalerHop(count: jump, lift: size * 0.1, shrink: 0))
        }
        .animation(Motion.keyframes(0.45), value: hops)
        .animation(Motion.fade, value: mood)
        .onChange(of: mood) { m in
            if m == .cheer && animated && !reduceMotion && !Demo.still { hops += 1 }
        }
    }

    private var layers: some View {
        ZStack {
            TalerArt(layer: .arms, mood: mood)
                .id(mood)
                .transition(.opacity)
            TalerArt(layer: .coin, mood: .happy)
            TalerArt(layer: .face, mood: mood)
                .id(mood)
                .transition(.opacity)
            TalerEyes(mood: mood, animated: animated)
                .id(mood)
                .transition(.opacity)
        }
    }
}

/// Kleiner Freudensprung: Jede Erhöhung von `count` spielt ihn einmal ab. In Ruhe steht der Zähler auf einer ganzen Zahl,
/// der Sprung endet also immer am Boden. `lift` hebt die Figur, `shrink` verkleinert den Schatten, solange sie in der Luft ist.
private struct TalerHop: GeometryEffect {
    var count: CGFloat
    let lift: CGFloat
    let shrink: CGFloat

    var animatableData: CGFloat {
        get { count }
        set { count = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let p: CGFloat = count - count.rounded(.down)
        let up: CGFloat = sin(p * .pi)
        let k: CGFloat = 1 - shrink * up
        let cx: CGFloat = size.width / 2
        let cy: CGFloat = size.height / 2
        let m = CGAffineTransform(translationX: cx, y: cy - lift * up)
            .scaledBy(x: k, y: k)
            .translatedBy(x: -cx, y: -cy)
        return ProjectionTransform(m)
    }
}

/// Ebenen des Maskottchens (im 140er-Raster der Web-SVGs)
private enum TalerLayer { case mini, arms, coin, face }

/// Eine unbewegte Ebene. Sie hat nur einfache Werte (Ebene, Stimmung): Solange die gleich bleiben, baut SwiftUI
/// die Ansicht nicht neu auf – Atmen, Blinzeln und Hüpfen zeichnen den Canvas also nicht neu.
private struct TalerArt: View {
    let layer: TalerLayer
    let mood: Taler.Mood

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 140
            ctx.scaleBy(x: s, y: s)
            TalerDraw.draw(layer, mood, &ctx)
        }
    }
}

/// Farben des Maskottchens (in beiden Modi gleich: Gold auf hellem wie dunklem Grund)
private enum TalerInk {
    static let ink = Color(hex: "#2b1d00")
    static let arm = Color(hex: "#7a5200")
    static let goldDark = Color(hex: "#c98d00")
    static let gold = Color(hex: "#f5b400")
    static let rim = Color(hex: "#e3a400")
    static let shine = Color(hex: "#fff3b0").opacity(0.9)
    static let blush = Color(hex: "#ff7a45").opacity(0.4)
    static let tongue = Color(hex: "#ff6b6b")
    static let tear = Color(hex: "#7cc7ff")
}

/// Feste Pfade des Maskottchens – einmal gelesen statt bei jedem Zeichnen
private enum TalerPaths {
    static let legs = SVGPath.parse("M59 110l-3 12M81 110l3 12")
    static let shine = SVGPath.parse("M38 46Q45.2 34.7 58 29")
    static let armsHappy = [SVGPath.parse("M26 74q-11 8-8 21"), SVGPath.parse("M114 68q13-6 12-23")]
    static let armsCheer = [SVGPath.parse("M27 58q-13-8-10-27"), SVGPath.parse("M113 58q13-8 10-27")]
    static let armsThink = [SVGPath.parse("M26 76q-8 10-4 20"), SVGPath.parse("M114 74q5 15-13 19")]
    static let armsSad = [SVGPath.parse("M26 78q-6 12-2 22"), SVGPath.parse("M114 78q6 12 2 22")]
    static let cheerEyes = SVGPath.parse("M50 64q6-8 12 0M78 64q6-8 12 0")
    static let cheerMouth = SVGPath.parse("M56 76q14 17 28 0z")
    static let cheerTongue = SVGPath.parse("M63 83.5q7 5 14 0q-7-4-14 0z")
    static let sparkleLeft = SVGPath.parse("M18 14l2 5 5 2-5 2-2 5-2-5-5-2 5-2z")
    static let sparkleRight = SVGPath.parse("M124 8l1.6 4 4 1.6-4 1.6-1.6 4-1.6-4-4-1.6 4-1.6z")
    static let thinkBrow = SVGPath.parse("M78 46q7-4 13 0")
    /// Innen höher als außen: Andersherum sähe Taler nach einem Fehler wütend statt traurig aus
    static let sadBrows = SVGPath.parse("M49 55l11-5M91 55l-11-5")
    static let sadMouth = SVGPath.parse("M59 86q11-9 22 0")
    static let tear = SVGPath.parse("M104 36q7 10 0 14q-7-4 0-14z")
    static let happyMouth = SVGPath.parse("M58 78q12 11 24 0")

    static func arms(_ mood: Taler.Mood) -> [Path] {
        switch mood {
        case .happy: return armsHappy
        case .cheer: return armsCheer
        case .think: return armsThink
        case .sad: return armsSad
        }
    }

    static func hands(_ mood: Taler.Mood) -> [CGPoint] {
        switch mood {
        case .happy: return [CGPoint(x: 18, y: 95), CGPoint(x: 126, y: 45)]
        case .cheer: return [CGPoint(x: 17, y: 31), CGPoint(x: 123, y: 31)]
        case .think: return [CGPoint(x: 22, y: 96), CGPoint(x: 101, y: 93)]
        case .sad: return [CGPoint(x: 24, y: 100), CGPoint(x: 116, y: 100)]
        }
    }
}

/// Lage der Augen je Stimmung (bei „cheer“ sind es geschlossene Bögen im Gesicht)
private enum TalerEyeSpec {
    static func centers(_ mood: Taler.Mood) -> [CGPoint] {
        switch mood {
        case .happy: return [CGPoint(x: 56, y: 62), CGPoint(x: 84, y: 62)]
        case .sad: return [CGPoint(x: 56, y: 64), CGPoint(x: 84, y: 64)]
        case .think: return [CGPoint(x: 57, y: 60), CGPoint(x: 85, y: 60)]
        case .cheer: return []
        }
    }

    /// Lichtpunkt relativ zur Augenmitte
    static func glint(_ mood: Taler.Mood) -> CGSize {
        mood == .think ? CGSize(width: 2, height: -4) : CGSize(width: 2, height: -2.5)
    }

    /// Höhe der Augenlinie (Drehpunkt beim Blinzeln)
    static func lineY(_ mood: Taler.Mood) -> CGFloat {
        centers(mood).first?.y ?? 62
    }
}

/// Zeichnet die Ebenen (gleiche Formen und Reihenfolge wie bisher; Arme und Beine überschneiden sich nicht,
/// deshalb dürfen die Beine jetzt mit dem Münzkörper über den Armen liegen)
private enum TalerDraw {
    static func draw(_ layer: TalerLayer, _ mood: Taler.Mood, _ ctx: inout GraphicsContext) {
        switch layer {
        case .mini:
            ctx.fill(ellipse(70, 74, 58, 58), with: .color(TalerInk.goldDark))
            ctx.fill(ellipse(70, 68, 58, 58), with: .color(TalerInk.gold))
            ctx.stroke(ellipse(70, 68, 46, 46), with: .color(TalerInk.rim), lineWidth: 5)
            face(mood, extras: false, eyes: true, &ctx)
        case .arms:
            for p in TalerPaths.arms(mood) { stroke(&ctx, p, TalerInk.arm, 6) }
            for h in TalerPaths.hands(mood) { ctx.fill(ellipse(h.x, h.y, 5.5, 5.5), with: .color(TalerInk.arm)) }
        case .coin:
            stroke(&ctx, TalerPaths.legs, TalerInk.arm, 6)
            ctx.fill(ellipse(53, 124, 9, 5), with: .color(TalerInk.arm))
            ctx.fill(ellipse(87, 124, 9, 5), with: .color(TalerInk.arm))
            ctx.fill(ellipse(70, 71, 46, 46), with: .color(TalerInk.goldDark))
            ctx.fill(ellipse(70, 66, 46, 46), with: .color(TalerInk.gold))
            ctx.stroke(ellipse(70, 66, 37, 37), with: .color(TalerInk.rim), lineWidth: 3)
            stroke(&ctx, TalerPaths.shine, TalerInk.shine, 5)
            ctx.fill(ellipse(45, 77, 6, 3.5), with: .color(TalerInk.blush))
            ctx.fill(ellipse(95, 77, 6, 3.5), with: .color(TalerInk.blush))
        case .face:
            face(mood, extras: true, eyes: false, &ctx)
        }
    }

    /// Gesicht; die Augen zeichnet bei der großen Figur die eigene Augen-Ebene (zum Blinzeln)
    static func face(_ mood: Taler.Mood, extras: Bool, eyes: Bool, _ ctx: inout GraphicsContext) {
        if eyes {
            let g = TalerEyeSpec.glint(mood)
            for c in TalerEyeSpec.centers(mood) {
                ctx.fill(ellipse(c.x, c.y, 5.5, 7), with: .color(TalerInk.ink))
                ctx.fill(ellipse(c.x + g.width, c.y + g.height, 2, 2), with: .color(.white))
            }
        }
        switch mood {
        case .cheer:
            stroke(&ctx, TalerPaths.cheerEyes, TalerInk.ink, 4)
            ctx.fill(TalerPaths.cheerMouth, with: .color(TalerInk.ink))
            ctx.fill(TalerPaths.cheerTongue, with: .color(TalerInk.tongue))
            if extras {
                ctx.fill(TalerPaths.sparkleLeft, with: .color(TalerInk.gold))
                ctx.fill(TalerPaths.sparkleRight, with: .color(TalerInk.gold))
            }
        case .think:
            stroke(&ctx, TalerPaths.thinkBrow, TalerInk.ink, 3.5)
            ctx.fill(ellipse(74, 81, 4.5, 3.5), with: .color(TalerInk.ink))
        case .sad:
            stroke(&ctx, TalerPaths.sadBrows, TalerInk.ink, 3.5)
            stroke(&ctx, TalerPaths.sadMouth, TalerInk.ink, 4)
            if extras { ctx.fill(TalerPaths.tear, with: .color(TalerInk.tear)) }
        case .happy:
            stroke(&ctx, TalerPaths.happyMouth, TalerInk.ink, 4)
        }
    }

    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: 2 * rx, height: 2 * ry))
    }

    static func stroke(_ ctx: inout GraphicsContext, _ path: Path, _ color: Color, _ w: CGFloat) {
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
}

/// Augen als eigene Ebene: Zum Blinzeln werden sie um die Augenlinie gestaucht, ohne neu zu zeichnen – und nur diese
/// kleine Ansicht wird dabei neu berechnet, nicht die ganze Figur.
private struct TalerEyes: View {
    let mood: Taler.Mood
    let animated: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var energy = Energy.shared
    @State private var closed = false

    /// Bei „cheer“ sind die Augen ohnehin geschlossene Bögen
    private var blinks: Bool { animated && mood != .cheer && !reduceMotion && !energy.saving && !Demo.still }

    var body: some View {
        let line: CGFloat = TalerEyeSpec.lineY(mood) / 140
        ZStack {
            TalerEyeShape(mood: mood, glint: false).fill(TalerInk.ink)
            TalerEyeShape(mood: mood, glint: true).fill(Color.white).opacity(closed ? 0 : 1)
        }
        .scaleEffect(x: 1, y: closed ? 0.22 : 1, anchor: UnitPoint(x: 0.5, y: line))
        .animation(closed ? Motion.press : Motion.fade, value: closed)
        .task(id: blinks) { try? await blinkForAWhile() }
    }

    /// Etwa 30 Sekunden lang ab und zu blinzeln, dann Ruhe. Eine neue Stimmung bringt neue Augen und fängt von vorn an.
    /// Verschwindet die Figur, bricht SwiftUI die Folge ab: `sleep` endet dann sofort, und die Augen stehen wieder offen.
    private func blinkForAWhile() async throws {
        guard blinks else { return }
        defer { closed = false }
        let end = Date().addingTimeInterval(30)
        while Date() < end {
            // Zufällige Pausen, damit mehrere Taler nicht im Gleichtakt blinzeln
            try await Task.sleep(nanoseconds: UInt64.random(in: 2_200_000_000 ... 5_200_000_000))
            // Ab und zu zweimal kurz hintereinander, wie echte Augen
            let times = Int.random(in: 0 ..< 6) == 0 ? 2 : 1
            for _ in 0 ..< times {
                closed = true
                try await Task.sleep(nanoseconds: 110_000_000)
                closed = false
                try await Task.sleep(nanoseconds: 180_000_000)
            }
        }
    }
}

private struct TalerEyeShape: Shape {
    let mood: Taler.Mood
    let glint: Bool

    func path(in r: CGRect) -> Path {
        let s: CGFloat = r.width / 140
        let g = TalerEyeSpec.glint(mood)
        var p = Path()
        for c in TalerEyeSpec.centers(mood) {
            let box: CGRect = glint
                ? CGRect(x: c.x + g.width - 2, y: c.y + g.height - 2, width: 4, height: 4)
                : CGRect(x: c.x - 5.5, y: c.y - 7, width: 11, height: 14)
            p.addEllipse(in: CGRect(x: r.minX + box.minX * s, y: r.minY + box.minY * s, width: box.width * s, height: box.height * s))
        }
        return p
    }
}

/// Kleine Goldmünze (für XP)
struct Coin: View {
    var size: CGFloat = 18
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            ctx.scaleBy(x: s, y: s)
            CoinArt.draw(&ctx)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Formen und Farben der Münze, einmal angelegt
private enum CoinArt {
    static let back = Path(ellipseIn: CGRect(x: 2.8, y: 3.6, width: 18.4, height: 18.4))
    static let face = Path(ellipseIn: CGRect(x: 2.8, y: 2.4, width: 18.4, height: 18.4))
    static let ring = Path(ellipseIn: CGRect(x: 6.2, y: 5.8, width: 11.6, height: 11.6))
    static let dark = Color(hex: "#c98d00")
    static let gold = Color(hex: "#f5b400")
    static let rim = Color(hex: "#d99a00")

    static func draw(_ ctx: inout GraphicsContext) {
        ctx.fill(back, with: .color(dark))
        ctx.fill(face, with: .color(gold))
        ctx.stroke(ring, with: .color(rim), lineWidth: 1.6)
    }
}

/// SF-Symbol-Namen für die Symbol-Namen der Web-Version.
func sf(_ name: String) -> String {
    switch name {
    case "check": return "checkmark"
    case "x": return "xmark"
    case "lock": return "lock.fill"
    case "book": return "book.fill"
    case "bolt": return "bolt.fill"
    case "star": return "star.fill"
    case "trophy": return "trophy.fill"
    case "crown": return "crown.fill"
    case "grad": return "graduationcap.fill"
    case "flag": return "flag.fill"
    case "flame": return "flame.fill"
    case "target": return "target"
    case "dumbbell": return "dumbbell.fill"
    case "path": return "map.fill"
    case "user": return "person.fill"
    case "coin": return "eurosign.circle.fill"
    case "chart": return "chart.line.uptrend.xyaxis"
    case "doc": return "doc.text.fill"
    case "pie": return "chart.pie.fill"
    case "house": return "house.fill"
    case "vault": return "lock.shield.fill"
    case "refresh": return "arrow.clockwise"
    case "sparkles": return "sparkles"
    case "bulb": return "lightbulb.fill"
    case "shield": return "shield.fill"
    case "sliders": return "slider.horizontal.3"
    case "calendar": return "calendar"
    case "search": return "magnifyingglass"
    case "globe": return "globe"
    default: return "circle.fill"
    }
}

/// Rechenzeichen oder Symbol einer Fertigkeit
struct SkillSymbol: View {
    let skill: Skill
    var size: CGFloat = 24
    var color: Color = .white

    var body: some View {
        Group {
            if let sym = skill.sym.map(I18n.symbol) {
                let n = sym.count
                let fontSize: CGFloat = n >= 3 ? size * 0.62 : (n == 2 ? size * 0.8 : size)
                Text(sym)
                    .font(rounded(fontSize, .heavy))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            } else {
                Image(systemName: sf(skill.icon ?? "star")).font(.system(size: size * 0.85, weight: .bold))
            }
        }
        .foregroundColor(color)
        .accessibilityHidden(true)
    }
}

/// Runde Münze mit Symbol (Knoten, Listen)
struct CoinBadge: View {
    let skill: Skill
    var size: CGFloat = 40
    var color: Color

    var body: some View {
        ZStack {
            Circle().fill(color)
            SkillSymbol(skill: skill, size: size * 0.45)
        }
        .frame(width: size, height: size)
    }
}
