import KopfkapitalCore
import SwiftUI

// Einstieg beim ersten Start: Begrüßung, Tagesziel, Einstiegspunkt (von vorne oder mit Einstufungstest).

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .hello
    @State private var goal = 20
    @State private var forward = true
    @State private var showRestore = false
    /// Geprüfter Code – wird erst übernommen, wenn das Blatt geschlossen ist
    @State private var pendingCode: String?
    /// Einstieg schon abgeschlossen (gegen schnelle Doppeltipps auf die letzte Auswahl)
    @State private var finished = false

    enum Step: Int { case hello, goal, level, pick }

    var body: some View {
        ZStack {
            K.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                // Der Kopf bleibt stehen (nur der Balken füllt sich), die Schritte gleiten darunter durch
                if step != .hello {
                    header
                        .transition(.opacity)
                }
                ZStack {
                    Group {
                        switch step {
                        case .hello: hello
                        case .goal: goalStep
                        case .level: levelStep
                        case .pick: pickStep
                        }
                    }
                    .id(step)
                    .transition(stepTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .sheet(isPresented: $showRestore, onDismiss: {
            guard let c = pendingCode else { return }
            pendingCode = nil
            if (try? store.restore(c)) != nil { store.showToast("Fortschritt übernommen") }
        }) {
            RestoreSheet(onValid: { pendingCode = $0 }).environmentObject(store)
        }
    }

    /// Vorwärts kommt der neue Schritt von rechts, zurück von links; bei „Bewegung reduzieren“ nur Überblendung.
    private var stepTransition: AnyTransition {
        if reduceMotion { return AnyTransition.opacity }
        let insert: Edge = forward ? .trailing : .leading
        let remove: Edge = forward ? .leading : .trailing
        return AnyTransition.asymmetric(insertion: AnyTransition.move(edge: insert).combined(with: .opacity),
                                        removal: AnyTransition.move(edge: remove).combined(with: .opacity))
    }

    private func go(_ s: Step) {
        guard s != step else { return }
        let fwd = s.rawValue > step.rawValue
        Haptics.tap()
        let anim: Animation = reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.42, dampingFraction: 0.86)
        if fwd == forward {
            withAnimation(anim) { step = s }
        } else {
            // Richtung zuerst umstellen, sonst gleitet der alte Schritt noch in die alte Richtung hinaus
            forward = fwd
            DispatchQueue.main.async { withAnimation(anim) { step = s } }
        }
    }

    private func back() {
        switch step {
        case .hello: break
        case .goal: go(.hello)
        case .level: go(.goal)
        case .pick: go(.level)
        }
    }

    /// Einstieg abschließen – nur einmal, auch wenn schnell zweimal getippt wird
    private func finish(jumpTo target: Int?) {
        guard !finished else { return }
        finished = true
        Haptics.success()
        store.finishOnboarding(goal: goal, jumpTo: target)
    }

    // MARK: Begrüßung

    private var hello: some View {
        VStack(spacing: 0) {
            ZStack {
                ZStack {
                    ForEach(DECO.indices, id: \.self) { i in
                        let d = DECO[i]
                        GeometryReader { g in
                            Text(d.0)
                                .font(rounded(d.3, .heavy))
                                .foregroundColor(K.pri.opacity(0.16))
                                .position(x: g.size.width * d.1 / 100, y: g.size.height * d.2 / 100)
                        }
                    }
                }
                .modifier(OnboardingEntrance(delay: 0.2, scale: 0.85, rise: 0))
                Taler(mood: .cheer, size: 190)
                    .modifier(OnboardingEntrance(delay: 0.05, scale: 0.5, rise: 28))
            }
            .frame(maxHeight: 300)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 14) {
                Text("Kopfkapital").font(rounded(40, .heavy)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                Text("Kopfrechnen für Bankkaufleute – in fünf Minuten am Tag.")
                    .font(rounded(19, .semibold))
                    .foregroundColor(K.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 12) {
                    Feature(icon: "map.fill", text: "Vom Einmaleins bis zu Zinsen, Devisen und Krediten")
                    Feature(icon: "flame.fill", text: "Tagesziel und Lernserie halten dich am Ball")
                    Feature(icon: "iphone", text: "Dein Fortschritt wird automatisch gespeichert")
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            Spacer(minLength: 12)
            VStack(spacing: 6) {
                Button("Los geht’s") { go(.goal) }
                    .buttonStyle(ChunkyButtonStyle())
                Button("Ich habe schon einen Sicherungscode") { showRestore = true }
                    .font(rounded(16))
                    .foregroundColor(K.pri)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    // MARK: Schritte

    /// Zurück-Knopf und Fortschritt (steht über allen Schritten außer der Begrüßung)
    private var header: some View {
        HStack(spacing: 14) {
            Button { back() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(K.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Zurück")
            Meter(value: progress, color: K.ok, height: 16)
                .accessibilityHidden(true)
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
    }

    private var progress: Double {
        switch step {
        case .hello: return 0
        case .goal: return 0.33
        case .level: return 0.66
        case .pick: return 0.85
        }
    }

    private func say(_ text: String, mood: Taler.Mood) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Taler(mood: mood, size: 84)
                .modifier(OnboardingEntrance(delay: 0.08, scale: 0.6, rise: 10))
            Text(text)
                .font(rounded(19, .semibold))
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 1.5))
                .modifier(OnboardingEntrance(delay: 0.16, scale: 0.94, rise: 6))
        }
    }

    private var goalStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    say("Wie viel möchtest du täglich üben?", mood: .happy)
                        .padding(.bottom, 8)
                    ForEach(GOALS, id: \.xp) { g in
                        Choice(selected: goal == g.xp, action: {
                            Haptics.tap()
                            goal = g.xp
                        }) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.title).font(rounded(18)).foregroundColor(K.ink)
                                Text(g.desc).font(.system(size: 14)).foregroundColor(K.ink2)
                            }
                            Spacer()
                            Text("\(g.xp) XP")
                                .font(rounded(14, .heavy))
                                .foregroundColor(goal == g.xp ? .white : K.ink2)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(goal == g.xp ? K.pri : K.bg3))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            Button("Weiter") { go(.level) }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
    }

    private var levelStep: some View {
        ScrollView {
            VStack(spacing: 12) {
                say("Wo möchtest du einsteigen?", mood: .think)
                    .padding(.bottom, 8)
                Choice(selected: false, action: { finish(jumpTo: nil) }) {
                    ChoiceIcon(icon: "flag.fill", color: K.ok)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ganz von vorne").font(rounded(18)).foregroundColor(K.ink)
                        Text("Mit den Grundlagen: plus, minus, mal, geteilt").font(.system(size: 14)).foregroundColor(K.ink2)
                    }
                    Spacer(minLength: 0)
                }
                Choice(selected: false, action: { go(.pick) }) {
                    ChoiceIcon(icon: "bolt.fill", color: K.gold2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ich habe Vorkenntnisse").font(rounded(18)).foregroundColor(K.ink)
                        Text("Mit einem kurzen Einstufungstest weiter vorne einsteigen").font(.system(size: 14)).foregroundColor(K.ink2)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
    }

    private var pickStep: some View {
        ScrollView {
            VStack(spacing: 10) {
                say("Wohin möchtest du springen? Im Test prüfen wir alles davor.", mood: .happy)
                    .padding(.bottom, 8)
                ForEach(1 ..< Curriculum.units.count, id: \.self) { i in
                    let u = Curriculum.units[i]
                    Choice(selected: false, action: { finish(jumpTo: i) }) {
                        Text("\(i + 1)")
                            .font(rounded(16, .heavy))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(K.unit(i)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(u.title).font(rounded(17)).foregroundColor(K.ink)
                            Text(u.desc).font(.system(size: 13)).foregroundColor(K.ink2).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }
}

private let DECO: [(String, CGFloat, CGFloat, CGFloat)] = [
    ("%", 8, 16, 34), ("€", 84, 12, 30), ("+", 14, 70, 26), ("÷", 86, 62, 30), ("×", 70, 84, 22), ("=", 24, 40, 20), ("‰", 76, 34, 20),
]

private struct Feature: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(K.pri)
                .frame(width: 34, height: 34)
                .background(Circle().fill(K.priSoft))
            Text(text).font(.system(size: 16)).foregroundColor(K.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ChoiceIcon: View {
    let icon: String
    let color: Color
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .bold))
            .foregroundColor(color)
            .frame(width: 40, height: 40)
            .background(Circle().fill(color.opacity(0.14)))
    }
}

/// Auswahlknopf im Einstieg: federt beim Drücken, die Auswahl wechselt weich
private struct Choice<Content: View>: View {
    let selected: Bool
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) { content }
                .multilineTextAlignment(.leading)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(selected ? K.priSoft : K.bg))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selected ? K.pri : K.line, lineWidth: 2))
        }
        .buttonStyle(OnboardingChoiceStyle())
        .animation(.easeOut(duration: 0.18), value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Auswahlkarte gibt beim Drücken sofort nach und federt beim Loslassen zurück
private struct OnboardingChoiceStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        OnboardingChoiceBody(configuration: configuration)
    }
}

private struct OnboardingChoiceBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = configuration.isPressed
        configuration.label
            .scaleEffect(p ? 0.96 : 1)
            .opacity(p ? 0.9 : 1)
            .animation(press(p), value: p)
    }

    private func press(_ down: Bool) -> Animation {
        if down { return .easeOut(duration: 0.08) }
        if reduceMotion { return .easeOut(duration: 0.15) }
        return .spring(response: 0.32, dampingFraction: 0.55)
    }
}

/// Auftritt beim Erscheinen: kommt mit Feder herein (bei „Bewegung reduzieren“ nur Einblenden)
private struct OnboardingEntrance: ViewModifier {
    var delay: Double = 0
    var scale: CGFloat = 0.6
    var rise: CGFloat = 16
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || reduceMotion ? 1 : scale)
            .offset(y: shown || reduceMotion ? 0 : rise)
            .opacity(shown ? 1 : 0)
            .onAppear {
                let anim: Animation = reduceMotion ? .easeOut(duration: 0.25) : .spring(response: 0.5, dampingFraction: 0.62)
                withAnimation(anim.delay(delay)) { shown = true }
            }
    }
}

/// Sicherungscode beim Einstieg einfügen
struct RestoreSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let onValid: (String) -> Void
    @State private var code = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Füge deinen Code ein – er beginnt mit „KK1:“.")
                    .font(.system(size: 16))
                    .foregroundColor(K.ink2)
                TextEditor(text: $code)
                    .font(.system(size: 14, design: .monospaced))
                    .frame(height: 140)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(K.bg2))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(K.line, lineWidth: 1.5))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityLabel("Sicherungscode")
                PasteButton(payloadType: String.self) { items in
                    if let t = items.first { code = t }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(K.pri)
                Spacer()
                Button("Fortschritt übernehmen") {
                    do {
                        _ = try AppState.importCode(code)
                        Haptics.success()
                        onValid(code)
                        dismiss()
                    } catch {
                        errorText = (error as? LocalizedError)?.errorDescription ?? "Der Code ist unvollständig oder beschädigt."
                        Haptics.error()
                    }
                }
                .buttonStyle(ChunkyButtonStyle())
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(20)
            .background(K.bg.ignoresSafeArea())
            .navigationTitle("Sicherungscode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
            }
            .alert("Das hat nicht geklappt", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
        .presentationDetents([.large])
    }
}
