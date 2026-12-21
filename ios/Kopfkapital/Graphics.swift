import KopfkapitalCore
import SwiftUI

// Maskottchen „Taler“, Münze und Symbole. Die Formen stammen aus den SVGs der Web-Version.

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
struct Taler: View {
    enum Mood { case happy, cheer, think, sad }

    var mood: Mood = .happy
    var size: CGFloat = 96
    /// Nur der Kopf (ohne Arme und Beine)
    var mini = false

    private static let ink = Color(hex: "#2b1d00")
    private static let arm = Color(hex: "#7a5200")
    private static let goldDark = Color(hex: "#c98d00")
    private static let gold = Color(hex: "#f5b400")
    private static let rim = Color(hex: "#e3a400")

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 140
            ctx.scaleBy(x: s, y: s)
            if mini { drawMini(&ctx) } else { drawFull(&ctx) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: 2 * rx, height: 2 * ry))
    }

    private func stroke(_ ctx: inout GraphicsContext, _ d: String, _ color: Color, _ w: CGFloat) {
        ctx.stroke(SVGPath.parse(d), with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }

    private func drawMini(_ ctx: inout GraphicsContext) {
        ctx.fill(ellipse(70, 74, 58, 58), with: .color(Self.goldDark))
        ctx.fill(ellipse(70, 68, 58, 58), with: .color(Self.gold))
        ctx.stroke(ellipse(70, 68, 46, 46), with: .color(Self.rim), lineWidth: 5)
        drawFace(&ctx, extras: false)
    }

    private func drawFull(_ ctx: inout GraphicsContext) {
        let arms: (String, String)
        let hands: ((CGFloat, CGFloat), (CGFloat, CGFloat))
        switch mood {
        case .happy: arms = ("M26 74q-11 8-8 21", "M114 68q13-6 12-23"); hands = ((18, 95), (126, 45))
        case .cheer: arms = ("M27 58q-13-8-10-27", "M113 58q13-8 10-27"); hands = ((17, 31), (123, 31))
        case .think: arms = ("M26 76q-8 10-4 20", "M114 74q5 15-13 19"); hands = ((22, 96), (101, 93))
        case .sad: arms = ("M26 78q-6 12-2 22", "M114 78q6 12 2 22"); hands = ((24, 100), (116, 100))
        }
        ctx.fill(ellipse(70, 133, 32, 4.5), with: .color(Color.black.opacity(0.1)))
        stroke(&ctx, "M59 110l-3 12M81 110l3 12", Self.arm, 6)
        ctx.fill(ellipse(53, 124, 9, 5), with: .color(Self.arm))
        ctx.fill(ellipse(87, 124, 9, 5), with: .color(Self.arm))
        stroke(&ctx, arms.0, Self.arm, 6)
        stroke(&ctx, arms.1, Self.arm, 6)
        ctx.fill(ellipse(hands.0.0, hands.0.1, 5.5, 5.5), with: .color(Self.arm))
        ctx.fill(ellipse(hands.1.0, hands.1.1, 5.5, 5.5), with: .color(Self.arm))
        ctx.fill(ellipse(70, 71, 46, 46), with: .color(Self.goldDark))
        ctx.fill(ellipse(70, 66, 46, 46), with: .color(Self.gold))
        ctx.stroke(ellipse(70, 66, 37, 37), with: .color(Self.rim), lineWidth: 3)
        stroke(&ctx, "M38 46Q45.2 34.7 58 29", Color(hex: "#fff3b0").opacity(0.9), 5)
        ctx.fill(ellipse(45, 77, 6, 3.5), with: .color(Color(hex: "#ff7a45").opacity(0.4)))
        ctx.fill(ellipse(95, 77, 6, 3.5), with: .color(Color(hex: "#ff7a45").opacity(0.4)))
        drawFace(&ctx, extras: true)
    }

    private func eye(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat) {
        ctx.fill(ellipse(x, y, 5.5, 7), with: .color(Self.ink))
        ctx.fill(ellipse(x + 2, y - 2.5, 2, 2), with: .color(.white))
    }

    private func drawFace(_ ctx: inout GraphicsContext, extras: Bool) {
        switch mood {
        case .cheer:
            stroke(&ctx, "M50 64q6-8 12 0M78 64q6-8 12 0", Self.ink, 4)
            ctx.fill(SVGPath.parse("M56 76q14 17 28 0z"), with: .color(Self.ink))
            ctx.fill(SVGPath.parse("M63 83.5q7 5 14 0q-7-4-14 0z"), with: .color(Color(hex: "#ff6b6b")))
            if extras {
                ctx.fill(SVGPath.parse("M18 14l2 5 5 2-5 2-2 5-2-5-5-2 5-2z"), with: .color(Self.gold))
                ctx.fill(SVGPath.parse("M124 8l1.6 4 4 1.6-4 1.6-1.6 4-1.6-4-4-1.6 4-1.6z"), with: .color(Self.gold))
            }
        case .think:
            ctx.fill(ellipse(57, 60, 5.5, 7), with: .color(Self.ink))
            ctx.fill(ellipse(59, 56, 2, 2), with: .color(.white))
            ctx.fill(ellipse(85, 60, 5.5, 7), with: .color(Self.ink))
            ctx.fill(ellipse(87, 56, 2, 2), with: .color(.white))
            stroke(&ctx, "M78 46q7-4 13 0", Self.ink, 3.5)
            ctx.fill(ellipse(74, 81, 4.5, 3.5), with: .color(Self.ink))
        case .sad:
            eye(&ctx, 56, 64)
            eye(&ctx, 84, 64)
            stroke(&ctx, "M49 52l11 4M91 52l-11 4", Self.ink, 3.5)
            stroke(&ctx, "M59 86q11-9 22 0", Self.ink, 4)
            if extras { ctx.fill(SVGPath.parse("M104 36q7 10 0 14q-7-4 0-14z"), with: .color(Color(hex: "#7cc7ff"))) }
        case .happy:
            eye(&ctx, 56, 62)
            eye(&ctx, 84, 62)
            stroke(&ctx, "M58 78q12 11 24 0", Self.ink, 4)
        }
    }
}

/// Kleine Goldmünze (für XP)
struct Coin: View {
    var size: CGFloat = 18
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 24
            ctx.scaleBy(x: s, y: s)
            ctx.fill(Path(ellipseIn: CGRect(x: 2.8, y: 3.6, width: 18.4, height: 18.4)), with: .color(Color(hex: "#c98d00")))
            ctx.fill(Path(ellipseIn: CGRect(x: 2.8, y: 2.4, width: 18.4, height: 18.4)), with: .color(Color(hex: "#f5b400")))
            ctx.stroke(Path(ellipseIn: CGRect(x: 6.2, y: 5.8, width: 11.6, height: 11.6)), with: .color(Color(hex: "#d99a00")), lineWidth: 1.6)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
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
    case "flag": return "flag.fill"
    case "flame": return "flame.fill"
    case "target": return "target"
    case "dumbbell": return "dumbbell.fill"
    case "path": return "map.fill"
    case "user": return "person.fill"
    case "coin": return "eurosign.circle.fill"
    case "chart": return "chart.line.uptrend.xyaxis"
    case "doc": return "doc.text.fill"
    case "house": return "house.fill"
    case "vault": return "lock.shield.fill"
    case "refresh": return "arrow.clockwise"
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
            if let sym = skill.sym {
                Text(sym)
                    .font(rounded(sym.count >= 3 ? size * 0.62 : sym.count == 2 ? size * 0.8 : size, .heavy))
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
