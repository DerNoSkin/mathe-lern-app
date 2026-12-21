import KopfkapitalCore
import SwiftUI
import UIKit

// Farben und Formen wie in der Web-Version (Kobaltblau + Gold), mit eigenem Dunkelmodus.

extension UIColor {
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: String) { self.init(uiColor: UIColor(hex: hex)) }

    /// Farbe mit eigenem Wert für den Dunkelmodus.
    static func dyn(_ light: String, _ dark: String) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

enum K {
    static let bg = Color.dyn("#ffffff", "#0c0f1f")
    static let bg2 = Color.dyn("#f2f4fc", "#161a31")
    static let bg3 = Color.dyn("#e5e9f6", "#21263f")
    static let line = Color.dyn("#dfe4f1", "#272d4a")
    static let ink = Color.dyn("#0e1330", "#eef0fb")
    static let ink2 = Color.dyn("#4b5274", "#aeb4cf")
    static let ink3 = Color.dyn("#7f86a3", "#7c82a2")
    static let pri = Color.dyn("#1240e0", "#5577ff")
    static let pri2 = Color.dyn("#0b2ca8", "#2c4bd1")
    static let priSoft = Color.dyn("#e8eeff", "#1b2452")
    static let gold = Color(hex: "#f5b400")
    static let gold2 = Color(hex: "#c08700")
    static let goldInk = Color.dyn("#6e4a00", "#f5c842")
    static let goldSoft = Color.dyn("#fff4cf", "#33290b")
    static let ok = Color.dyn("#0e9f6e", "#29c287")
    static let ok2 = Color.dyn("#087a53", "#18936a")
    static let okInk = Color.dyn("#066343", "#5fe0ad")
    static let okSoft = Color.dyn("#e1f5ec", "#0f2c22")
    static let bad = Color.dyn("#e5484d", "#ff6267")
    static let bad2 = Color.dyn("#b8333a", "#c7434a")
    static let badInk = Color.dyn("#a32c33", "#ff9a9d")
    static let badSoft = Color.dyn("#fdeceb", "#3a1618")
    static let lock = Color.dyn("#dde2ef", "#262c48")
    static let lock2 = Color.dyn("#c3c9db", "#1a1f37")
    static let lockInk = Color.dyn("#8b92ad", "#6c7395")
    static let flame = Color(hex: "#ff7a1a")

    /// Farbe einer Einheit
    static func unit(_ i: Int) -> Color {
        guard Curriculum.units.indices.contains(i) else { return pri }
        return Color(hex: Curriculum.units[i].color)
    }

    /// Dunklere Kante einer Einheit (für 3D-Knöpfe)
    static func unitEdge(_ i: Int) -> Color {
        guard Curriculum.units.indices.contains(i) else { return pri2 }
        return Color(uiColor: UIColor(hex: Curriculum.units[i].color).shaded(-0.32))
    }
}

extension UIColor {
    /// Abdunkeln (f < 0) oder aufhellen (f > 0) wie shade() in der Web-Version.
    func shaded(_ f: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func m(_ c: CGFloat) -> CGFloat { f < 0 ? c * (1 + f) : c + (1 - c) * f }
        return UIColor(red: m(r), green: m(g), blue: m(b), alpha: a)
    }
}

/// Runde Systemschrift (SF Rounded) – passt zum verspielten Stil.
func rounded(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}

// MARK: Knöpfe

/// Großer 3D-Knopf wie bei Lern-Apps: farbige Fläche mit dunklerer Kante, gibt beim Drücken nach.
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = K.pri
    var edge: Color = K.pri2
    var fg: Color = .white
    var height: CGFloat = 54

    func makeBody(configuration: Configuration) -> some View {
        ChunkyBody(configuration: configuration, color: color, edge: edge, fg: fg, height: height)
    }
}

private struct ChunkyBody: View {
    let configuration: ButtonStyleConfiguration
    let color: Color
    let edge: Color
    let fg: Color
    let height: CGFloat
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let pressed = configuration.isPressed && enabled
        // Kante als Hintergrund (nicht als eigene Ebene), damit der Knopf nur so hoch wird wie sein Inhalt
        configuration.label
            .font(rounded(17))
            .foregroundColor(enabled ? fg : K.lockInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(enabled ? color : K.lock))
            .offset(y: pressed ? 4 : 0)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(enabled ? edge : K.lock2).offset(y: 4))
            .padding(.bottom, 4)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

/// Zurückhaltender Knopf mit Rahmen.
struct GhostButtonStyle: ButtonStyle {
    var fg: Color = K.pri

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(rounded(16))
            .foregroundColor(fg)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Kachel, die beim Antippen leicht nachgibt.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// XP-Abzeichen „+10 XP“ in Knöpfen
struct XPTag: View {
    let xp: Int
    var body: some View {
        Text("+\(xp) XP")
            .font(rounded(13, .heavy))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white.opacity(0.22)))
    }
}

// MARK: Balken

struct Meter: View {
    var value: Double
    var color: Color = K.pri
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(K.bg3)
                Capsule().fill(color)
                    .frame(width: max(value > 0 ? height : 0, g.size.width * CGFloat(min(1, max(0, value)))))
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: value)
    }
}

/// Karte mit Hintergrund und Rand
struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(K.bg2))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(K.line, lineWidth: 1))
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(rounded(20)).foregroundColor(K.ink)
            Spacer()
            if let trailing { Text(trailing).font(rounded(13, .semibold)).foregroundColor(K.ink3) }
        }
        .padding(.top, 18)
        .accessibilityAddTraits(.isHeader)
    }
}
