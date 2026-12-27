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
    /// Auftritt der Begrüßung – nur beim ersten Erscheinen, nicht beim Zurückblättern
    @State private var shown = false
    /// Zeitpunkt des letzten Umblätterns
    @State private var turned = Date.distantPast

    enum Step: Int { case hello, goal, level, pick }

    var body: some View {
        ZStack {
            K.bg.ignoresSafeArea()
            ZStack {
                Group {
                    switch step {
                    case .hello: hello
                    case .goal: goalStep.padding(.top, OnboardingView.headerHeight)
                    case .level: levelStep.padding(.top, OnboardingView.headerHeight)
                    case .pick: pickStep.padding(.top, OnboardingView.headerHeight)
                    }
                }
                .id(step)
                .transition(stepTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Der Kopf bleibt stehen (nur der Balken füllt sich), die Schritte gleiten darunter durch. Er liegt darüber,
        // statt Platz zu belegen – sonst rückte die Begrüßung beim Weiterblättern nach unten.
        .overlay(alignment: .top) {
            // VoiceOver liest den Kopf trotzdem zuerst. Als Gruppe – sonst gilt der ganze Kopf samt Balken als „Zurück“, und
            // VoiceOver und Sprachsteuerung tippen in seine Mitte statt auf den Pfeil
            if step != .hello {
                header
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(1)
                    .transition(.opacity)
            }
        }
        .onAppear { shown = true }
        .sheet(isPresented: $showRestore, onDismiss: {
            guard let c = pendingCode else { return }
            pendingCode = nil
            if (try? store.restore(c)) != nil { store.showToast(tr("Fortschritt übernommen")) }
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
        turned = Date()
        Haptics.tap()
        let anim: Animation = Motion.pick(Motion.smooth, reduceMotion)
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
            LangPicker()
                .frame(width: 270)
                .padding(.top, 10)
                .entrance(shown)
            // Nimmt den freien Platz: Auf kleinen iPhones wird Taler kleiner, statt den Titel zu überdecken
            GeometryReader { g in hero(g.size) }
                .frame(maxHeight: 300)
                .layoutPriority(1)
                .accessibilityHidden(true)
                .entrance(shown)
            VStack(alignment: .leading, spacing: 14) {
                Text("Kopfkapital").font(rounded(40, .heavy)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                Text(tr("Kopfrechnen für Bankkaufleute – in fünf Minuten am Tag."))
                    .font(rounded(19, .semibold))
                    .foregroundColor(K.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 12) {
                    Feature(icon: "map.fill", text: tr("Vom Einmaleins bis zu Zinsen, Devisen und Krediten"))
                    Feature(icon: "flame.fill", text: tr("Tagesziel und Lernserie halten dich am Ball"))
                    Feature(icon: "iphone", text: tr("Dein Fortschritt wird automatisch gespeichert"))
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            .entrance(shown, index: 1)
            Spacer(minLength: 12)
            VStack(spacing: 6) {
                Button(tr("Los geht’s")) { go(.goal) }
                    .buttonStyle(ChunkyButtonStyle())
                Button { showRestore = true } label: {
                    Text(tr("Ich habe schon einen Sicherungscode"))
                        .font(rounded(16))
                        .foregroundColor(K.pri)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .entrance(shown, index: 2)
        }
    }

    /// Taler zwischen Rechenzeichen
    private func hero(_ area: CGSize) -> some View {
        let taler: CGFloat = min(190, area.height)
        return ZStack {
            ForEach(DECO.indices, id: \.self) { i in
                let d = DECO[i]
                Text(d.0)
                    .font(rounded(d.3, .heavy))
                    .foregroundColor(K.pri.opacity(0.16))
                    .position(x: area.width * d.1 / 100, y: area.height * d.2 / 100)
            }
            Taler(mood: .cheer, size: taler)
        }
        .frame(width: area.width, height: area.height)
    }

    // MARK: Schritte

    private static let headerHeight: CGFloat = 52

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
            .buttonStyle(PressableStyle())
            .accessibilityLabel(tr("Zurück"))
            Meter(value: progress, color: K.ok, height: 16)
                .accessibilityHidden(true)
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .frame(height: OnboardingView.headerHeight)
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
            Text(text)
                .font(rounded(19, .semibold))
                .foregroundColor(K.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 1.5))
        }
    }

    private var goalStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    say(tr("Wie viel möchtest du täglich üben?"), mood: .happy)
                        .padding(.bottom, 8)
                    ForEach(GOALS, id: \.xp) { g in
                        Choice(selected: goal == g.xp, action: {
                            guard goal != g.xp else { return }
                            Haptics.selection()
                            goal = g.xp
                        }) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.title).font(rounded(18)).foregroundColor(K.ink)
                                Text(g.desc).font(.system(size: 14)).foregroundColor(K.ink2)
                            }
                            Spacer()
                            Text(tr("\(g.xp) XP"))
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
            Button(tr("Weiter")) { go(.level) }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
    }

    private var levelStep: some View {
        ScrollView {
            VStack(spacing: 12) {
                say(tr("Wo möchtest du einsteigen?"), mood: .think)
                    .padding(.bottom, 8)
                Choice(selected: false, action: { finish(jumpTo: nil) }) {
                    ChoiceIcon(icon: "flag.fill", color: K.ok)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Ganz von vorne")).font(rounded(18)).foregroundColor(K.ink)
                        Text(tr("Mit den Grundlagen: plus, minus, mal, geteilt")).font(.system(size: 14)).foregroundColor(K.ink2)
                    }
                    Spacer(minLength: 0)
                }
                Choice(selected: false, action: { go(.pick) }) {
                    ChoiceIcon(icon: "bolt.fill", color: K.gold2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Ich habe Vorkenntnisse")).font(rounded(18)).foregroundColor(K.ink)
                        Text(tr("Mit einem kurzen Einstufungstest weiter vorne einsteigen")).font(.system(size: 14)).foregroundColor(K.ink2)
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
                say(tr("Wohin möchtest du springen? Im Test prüfen wir alles davor."), mood: .happy)
                    .padding(.bottom, 8)
                ForEach(1 ..< Curriculum.units.count, id: \.self) { i in
                    let u = Curriculum.units[i]
                    Choice(selected: false, action: {
                        // Der zweite Tipp eines Doppeltipps auf „Ich habe Vorkenntnisse“ landet schon hier
                        guard Date().timeIntervalSince(turned) > 0.35 else { return }
                        finish(jumpTo: i)
                    }) {
                        Text("\(i + 1)")
                            .font(rounded(16, .heavy))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(K.unit(i)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr(u.title)).font(rounded(17)).foregroundColor(K.ink)
                            Text(tr(u.desc)).font(.system(size: 13)).foregroundColor(K.ink2).lineLimit(3)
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
        .buttonStyle(PressableStyle())
        .animation(Motion.snappy, value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
            ScrollView {
                fields.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            // Der Knopf bleibt über der Tastatur stehen, auch auf kleinen iPhones
            .safeAreaInset(edge: .bottom, spacing: 0) { confirm }
            .background(K.sheet.ignoresSafeArea())
            .navigationTitle(tr("Sicherungscode"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen")) { dismiss() } }
            }
            .alert(tr("Das hat nicht geklappt"), isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
        .presentationDetents([.large])
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("Füge deinen Code ein – er beginnt mit „KK1:“."))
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
                .accessibilityLabel(tr("Sicherungscode"))
            PasteButton(payloadType: String.self) { items in
                // Kann außerhalb des Hauptthreads ankommen
                guard let t = items.first else { return }
                DispatchQueue.main.async { code = t }
            }
            .labelStyle(.titleAndIcon)
            .buttonBorderShape(.capsule)
            .tint(K.pri)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var confirm: some View {
        Button(tr("Fortschritt übernehmen")) {
            do {
                _ = try AppState.importCode(code)
                Haptics.success()
                onValid(code)
                dismiss()
            } catch {
                errorText = (error as? LocalizedError)?.errorDescription ?? tr("Der Code ist unvollständig oder beschädigt.")
                Haptics.error()
            }
        }
        .buttonStyle(ChunkyButtonStyle())
        .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(K.sheet)
    }
}
