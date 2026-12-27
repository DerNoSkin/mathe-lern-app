import KopfkapitalCore
import SwiftUI
import UIKit

// Farben und Formen wie in der Web-Version (Kobaltblau + Gold), mit eigenem Dunkelmodus.

extension UIColor {
    /// "#rrggbb" → Farbe (ohne den seit iOS 13 veralteten Scanner)
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt64(s, radix: 16) ?? 0
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: String) { self.init(uiColor: UIColor(hex: hex)) }

    /// Farbe mit eigenem Wert für den Dunkelmodus. Beide Werte werden einmal umgerechnet, nicht bei jedem Zeichnen.
    static func dyn(_ light: String, _ dark: String) -> Color {
        let l = UIColor(hex: light)
        let d = UIColor(hex: dark)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? d : l })
    }
}

enum K {
    // Dunkelmodus wie bei Apple: echtes Schwarz als Grund (OLED-Punkte sind dann aus), darüber Stufe für Stufe heller –
    // Blatt, Karte, Fläche auf der Karte. `LaunchBackground` in den Assets muss zu `bg` passen, sonst blitzt der Start.
    static let bg = Color.dyn("#ffffff", "#000000")
    /// Grund von Blättern, die über dem Bildschirm liegen
    static let sheet = Color.dyn("#ffffff", "#11131d")
    static let bg2 = Color.dyn("#f2f4fc", "#171926")
    static let bg3 = Color.dyn("#e5e9f6", "#2a2d40")
    static let line = Color.dyn("#dfe4f1", "#31354b")
    static let ink = Color.dyn("#0e1330", "#eef0fb")
    static let ink2 = Color.dyn("#4b5274", "#aeb4cf")
    static let ink3 = Color.dyn("#7f86a3", "#868cab")
    static let pri = Color.dyn("#1240e0", "#5577ff")
    static let pri2 = Color.dyn("#0b2ca8", "#2c4bd1")
    static let priSoft = Color.dyn("#e8eeff", "#151c42")
    static let gold = Color(hex: "#f5b400")
    static let gold2 = Color(hex: "#c08700")
    static let goldInk = Color.dyn("#6e4a00", "#f5c842")
    /// Schrift und Symbole auf goldener Fläche – in beiden Darstellungen dunkel (goldInk ist im Dunkelmodus hell)
    static let onGold = Color(hex: "#6e4a00")
    static let goldSoft = Color.dyn("#fff4cf", "#33290b")
    // Dunkelmodus: Grün und Rot etwas tiefer, damit weiße Schrift auf „Prüfen“, „Weiter“ und „Verstanden“
    // lesbar bleibt (vorher 2,3:1 bzw. 2,9:1, jetzt über 3:1); auf dem dunklen Grund bleiben beide kräftig.
    static let ok = Color.dyn("#0e9f6e", "#1fa673")
    static let ok2 = Color.dyn("#087a53", "#167450")
    static let okInk = Color.dyn("#066343", "#5fe0ad")
    static let okSoft = Color.dyn("#e1f5ec", "#0f2c22")
    static let bad = Color.dyn("#e5484d", "#f0545a")
    static let bad2 = Color.dyn("#b8333a", "#c7434a")
    static let badInk = Color.dyn("#a32c33", "#ff9a9d")
    static let badSoft = Color.dyn("#fdeceb", "#3a1618")
    static let lock = Color.dyn("#dde2ef", "#2c2f43")
    static let lock2 = Color.dyn("#c3c9db", "#1d1f2e")
    static let lockInk = Color.dyn("#8b92ad", "#7f86a5")
    static let flame = Color(hex: "#ff7a1a")
    /// Hinweis unten: immer dunkel mit weißer Schrift, im Dunkelmodus hell genug, um sich vom Schwarz abzuheben
    static let toast = Color.dyn("#0e1330", "#34384f")

    /// Einheitsfarben einmal umgerechnet (sie werden in vielen Ansichten bei jedem Neuaufbau abgefragt)
    private static let unitFaces: [Color] = Curriculum.units.map { Color(hex: $0.color) }
    private static let unitEdges: [Color] = Curriculum.units.map { Color(uiColor: UIColor(hex: $0.color).shaded(-0.32)) }
    private static let unitInks: [Color] = Curriculum.units.map { u in
        let base = UIColor(hex: u.color)
        let bright = base.shaded(0.4)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? bright : base })
    }

    /// Farbe einer Einheit (für Flächen mit weißer Schrift)
    static func unit(_ i: Int) -> Color {
        unitFaces.indices.contains(i) ? unitFaces[i] : pri
    }

    /// Einheitsfarbe für Schrift, Linien und Balken: im Dunkelmodus aufgehellt, damit sie sich vom dunklen Grund abhebt
    /// (über 5:1 statt teils nur 2:1).
    static func unitInk(_ i: Int) -> Color {
        unitInks.indices.contains(i) ? unitInks[i] : pri
    }

    /// Dunklere Kante einer Einheit (für 3D-Knöpfe)
    static func unitEdge(_ i: Int) -> Color {
        unitEdges.indices.contains(i) ? unitEdges[i] : pri2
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

/// Lesetext, der mit der in iOS eingestellten Textgröße wächst (bei „Standard“ genau `size`)
struct ReadingText: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let digits: Bool

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, digits: Bool) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
        self.design = design
        self.digits = digits
    }

    func body(content: Content) -> some View {
        let font: Font = .system(size: size, weight: weight, design: design)
        content.font(digits ? font.monospacedDigit() : font)
    }
}

extension View {
    /// `digits`: Ziffern gleich breit
    func reading(_ size: CGFloat, _ weight: Font.Weight = .regular, _ design: Font.Design = .default, digits: Bool = false) -> some View {
        modifier(ReadingText(size: size, weight: weight, design: design, digits: digits))
    }
}

// MARK: Bewegung

/// Gemeinsame Bewegungen im Stil von iOS: Federn ohne Nachwippen für Wechsel und Übergänge,
/// ein wenig Federung nur für Antippen und Belohnungen. Entspricht .smooth, .snappy und .bouncy aus iOS 17.
enum Motion {
    /// Wechsel von Zuständen, Ein- und Ausblenden, Übergänge (ohne Nachschwingen)
    static let smooth = Animation.spring(response: 0.42, dampingFraction: 1)
    /// Reaktion auf Antippen, Auswahl, kleine Sprünge (kaum Nachschwingen)
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.86)
    /// Belohnungen (Erfolg, Freischalten): lebendig, aber ohne Wackeln
    static let bouncy = Animation.spring(response: 0.5, dampingFraction: 0.74)
    /// Werte und Balken, die wachsen
    static let grow = Animation.spring(response: 0.6, dampingFraction: 1)
    /// Großer Auftritt (Abzeichen, Flamme): langsamer, mit einem Hauch Federung
    static let reveal = Animation.spring(response: 0.7, dampingFraction: 0.8)
    /// Reine Überblendung (auch für „Bewegung reduzieren“)
    static let fade = Animation.easeInOut(duration: 0.2)
    /// Eindrücken beim Antippen (sofort)
    static let press = Animation.easeOut(duration: 0.06)
    /// Loslassen nach dem Antippen: kurze Feder ohne Wackeln
    static let release = Animation.spring(response: 0.3, dampingFraction: 0.74)
    /// Linien, Ringe und Glanz, die sich einmal zeichnen
    static let draw = Animation.easeInOut(duration: 0.8)
    /// Ein halber Atemzug im Leerlauf (siehe `IdleBreath`)
    static let breath = Animation.easeInOut(duration: breathSeconds)
    static let breathSeconds = 1.6

    /// Gleichmäßiger Taktgeber für Effekte, deren Kurve im Effekt selbst steckt (Schütteln, Hüpfen, Aufploppen)
    static func keyframes(_ seconds: Double) -> Animation { .linear(duration: seconds) }

    /// Bei „Bewegung reduzieren“ nur überblenden
    static func pick(_ a: Animation, _ reduceMotion: Bool) -> Animation { reduceMotion ? fade : a }
}

/// Einheitlicher Auftritt von Karten und Abschnitten: weich einblenden, dabei 12 Punkte nach oben gleiten, leicht gestaffelt.
/// Der Zustand springt sofort um – Knöpfe sind gleich antippbar, nur das Bild läuft nach.
/// Bei „Bewegung reduzieren“ nur Überblendung.
struct Entrance: ViewModifier {
    let shown: Bool
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let delay: Double = 0.05 * Double(min(index, 6))
        let dy: CGFloat = (shown || reduceMotion) ? 0 : 12
        content
            .opacity(shown ? 1 : 0)
            .offset(y: dy)
            .animation(Motion.pick(Motion.smooth, reduceMotion).delay(delay), value: shown)
    }
}

extension View {
    /// Gestaffelter Auftritt (siehe `Entrance`); `index` ist die Position auf dem Bildschirm
    func entrance(_ shown: Bool, index: Int = 0) -> some View { modifier(Entrance(shown: shown, index: index)) }
}

// MARK: Akku

/// Stromsparmodus des iPhones. Grundregel der App: In Ruhe steht das Bild still – bewegt wird nur, wenn etwas passiert.
/// Im Stromsparmodus entfällt auch die kurze Bewegung im Leerlauf.
final class Energy: ObservableObject {
    static let shared = Energy()

    @Published private(set) var saving: Bool
    private var observer: NSObjectProtocol?

    private init() {
        saving = ProcessInfo.processInfo.isLowPowerModeEnabled
        observer = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.saving = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}

/// Ruhige Bewegung im Leerlauf (Maskottchen, aktueller Knoten): ein paar Atemzüge nach dem Erscheinen und immer, wenn sich
/// `restart` ändert, danach Stillstand. Eine Endlos-Animation müsste das iPhone bis zu 120-mal in der Sekunde neu zeichnen,
/// auch während man nur überlegt; steht das Bild, ruht die Grafik und das Display senkt seine Bildrate.
struct IdleBreath<Content: View>: View {
    var restart = 0
    var breaths = 3
    var active = true
    /// `true`: eingeatmet, `false`: Ruhelage (damit beginnt und endet jede Bewegung)
    @ViewBuilder var content: (Bool) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var energy = Energy.shared
    @State private var up = false
    /// Laufende Folge; ältere verzögerte Schritte erkennen daran, dass sie aufhören sollen
    @State private var run = 0

    /// Im Vorführmodus steht alles still (Bildschirmfotos und Oberflächentests brauchen ein gleichbleibendes Bild).
    private var allowed: Bool { active && !reduceMotion && !energy.saving && !Demo.still }

    var body: some View {
        content(up)
            .animation(Motion.breath, value: up)
            .onAppear { start() }
            .onDisappear { stop() }
            .onChange(of: restart) { _ in start() }
            .onChange(of: allowed) { ok in if ok { start() } else { stop() } }
    }

    private func start() {
        guard allowed else { return }
        run += 1
        // Erst nach dem Einblenden anfangen, damit die Bewegung keine andere Änderung mitnimmt
        step(run, left: 2 * breaths + (up ? 1 : 0), after: 0.3)
    }

    private func step(_ id: Int, left: Int, after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard run == id, left > 0 else { return }
            up.toggle()
            step(id, left: left - 1, after: Motion.breathSeconds)
        }
    }

    private func stop() {
        run += 1
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { up = false }
    }
}

// MARK: Knöpfe

/// Gemeinsame Bewegung der Knöpfe: Eindrücken sofort, Loslassen mit kleiner Feder
/// (bei „Bewegung reduzieren“ ohne Nachschwingen).
private enum ThemeMotion {
    static func press(_ down: Bool, _ reduceMotion: Bool) -> Animation {
        down ? Motion.press : Motion.pick(Motion.release, reduceMotion)
    }
}

/// Großer 3D-Knopf wie bei Lern-Apps: farbige Fläche mit dunklerer Kante. Gibt beim Antippen sofort nach,
/// federt beim Loslassen zurück und blendet beim Aktivieren/Deaktivieren weich in die neue Farbe über.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed && enabled
        let depth: CGFloat = 4
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        // Kante als Hintergrund (nicht als eigene Ebene), damit der Knopf nur so hoch wird wie sein Inhalt.
        // Der senkrechte Innenabstand wirkt nur, wenn die Beschriftung zweizeilig wird.
        configuration.label
            .font(rounded(17))
            .foregroundColor(enabled ? fg : K.lockInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(shape.fill(enabled ? color : K.lock))
            .offset(y: pressed ? depth : 0)
            .animation(ThemeMotion.press(pressed, reduceMotion), value: pressed)
            .background(shape.fill(enabled ? edge : K.lock2).offset(y: depth))
            .padding(.bottom, depth)
            .contentShape(Rectangle())
            .animation(Motion.fade, value: enabled)
    }
}

/// Zurückhaltender Knopf mit Rahmen: wird beim Drücken eine Stufe dunkler (im Dunkelmodus heller) und federt.
struct GhostButtonStyle: ButtonStyle {
    var fg: Color = K.pri

    func makeBody(configuration: Configuration) -> some View {
        ThemeGhostBody(configuration: configuration, fg: fg)
    }
}

private struct ThemeGhostBody: View {
    let configuration: ButtonStyleConfiguration
    let fg: Color
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed && enabled
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .font(rounded(16))
            .foregroundColor(enabled ? fg : K.lockInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(shape.fill(pressed ? K.bg3 : K.bg2))
            .overlay(shape.stroke(K.line, lineWidth: 2))
            .contentShape(Rectangle())
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .animation(ThemeMotion.press(pressed, reduceMotion), value: pressed)
    }
}

/// Kachel, die beim Antippen federnd nachgibt und leicht gedimmt wird.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ThemePressBody(configuration: configuration)
    }
}

private struct ThemePressBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .opacity(pressed ? 0.85 : 1)
            .animation(ThemeMotion.press(pressed, reduceMotion), value: pressed)
    }
}

/// XP-Abzeichen „+10 XP“ in Knöpfen. Bricht nie um; die dunkle Unterlage hält weiße Schrift
/// auf allen Knopffarben gut lesbar (auch im Dunkelmodus).
struct XPTag: View {
    let xp: Int
    var body: some View {
        Text("+\(xp) XP")
            .font(rounded(13, .heavy))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.black.opacity(0.16)))
    }
}

// MARK: Balken

/// Fortschrittsbalken wie bei Duolingo: weiche Feder beim Füllen, heller Glanzstreifen oben und ein kurzes
/// Aufleuchten, wenn er wächst. Werte außerhalb 0…1 werden begrenzt.
/// `animation` bestimmt die Bewegung bei Wertänderungen (z. B. `Motion.keyframes(0.2)` für einen ablaufenden
/// Zeitbalken); `nil` schaltet sie ab. Bei „Bewegung reduzieren“ und mit `Transaction.disablesAnimations`
/// springt der Balken direkt auf den neuen Wert.
struct Meter: View {
    var value: Double
    var color: Color
    var height: CGFloat
    var animation: Animation?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Zuletzt gezeigter Wert – daran erkennt der Balken, ob er wächst
    @State private var shown: Double
    @State private var glow = false
    @State private var glowRun = 0

    init(value: Double, color: Color = K.pri, height: CGFloat = 10,
         animation: Animation? = Motion.grow) {
        self.value = value
        self.color = color
        self.height = height
        self.animation = animation
        _shown = State(initialValue: Meter.clamp(value))
    }

    var body: some View {
        let v = Meter.clamp(value)
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(K.bg3)
                ThemeMeterBar(color: color, width: Meter.fillWidth(v, total: g.size.width, height: height), height: height, glow: glow)
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .animation(reduceMotion ? nil : animation, value: v)
        .onChange(of: v) { nv in
            let up = nv > shown + 0.0005
            shown = nv
            if up { flash() }
        }
    }

    private static func clamp(_ v: Double) -> Double {
        v.isNaN ? 0 : min(1, max(0, v))
    }

    /// Breite der Füllung: 0 bleibt leer, kleine Werte zeigen einen runden Punkt, nie breiter als die Bahn
    private static func fillWidth(_ v: Double, total: CGFloat, height: CGFloat) -> CGFloat {
        guard v > 0, total > 0 else { return 0 }
        let raw: CGFloat = total * CGFloat(v)
        let least: CGFloat = min(height, total)
        return min(total, max(least, raw))
    }

    /// Kurz aufleuchten und wieder abklingen (schnelle Folgen verlängern das Leuchten, statt zu flackern)
    private func flash() {
        let run = glowRun + 1
        glowRun = run
        withAnimation(Motion.fade) { glow = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard glowRun == run else { return }
            withAnimation(Motion.smooth) { glow = false }
        }
    }
}

/// Gefüllter Teil des Balkens mit Glanzstreifen (wie in der Web-Version: oben, eingerückt, 35 % Weiß)
private struct ThemeMeterBar: View {
    let color: Color
    let width: CGFloat
    let height: CGFloat
    let glow: Bool

    var body: some View {
        let inset: CGFloat = height * 0.5
        let shineW: CGFloat = max(0, width - 2 * inset)
        let shineH: CGFloat = max(1.5, height * 0.25)
        let shineTop: CGFloat = height * 0.25
        Capsule()
            .fill(color)
            .overlay(alignment: .topLeading) {
                Capsule()
                    .fill(Color.white.opacity(shineW > 1 ? 0.35 : 0))
                    .frame(width: shineW, height: shineH)
                    .offset(x: inset, y: shineTop)
            }
            .overlay(Capsule().fill(Color.white.opacity(glow ? 0.3 : 0)))
            .clipShape(Capsule())
            .frame(width: width, height: height)
    }
}

/// Karte mit Hintergrund und Rand (Rand innen, damit nichts über den Rahmen ragt)
struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(K.bg2))
            .overlay(shape.strokeBorder(K.line, lineWidth: 1))
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text).font(rounded(20)).foregroundColor(K.ink)
            Spacer(minLength: 8)
            // ink2 statt ink3: kleine Schrift braucht im hellen Modus mehr Kontrast (vorher 3,6:1)
            if let trailing { Text(trailing).font(rounded(13, .semibold)).foregroundColor(K.ink2).lineLimit(1) }
        }
        .padding(.top, 18)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Kurze Inhalte sollen nicht federn (ab iOS 16.4).
    @ViewBuilder func softBounce() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }
}
