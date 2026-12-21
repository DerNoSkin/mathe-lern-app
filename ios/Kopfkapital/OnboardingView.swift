import KopfkapitalCore
import SwiftUI

// Einstieg beim ersten Start: Begrüßung, Tagesziel, Einstiegspunkt (von vorne oder mit Einstufungstest).

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var step: Step = .hello
    @State private var goal = 20
    @State private var forward = true
    @State private var showRestore = false
    /// Geprüfter Code – wird erst übernommen, wenn das Blatt geschlossen ist
    @State private var pendingCode: String?

    enum Step: Int { case hello, goal, level, pick }

    var body: some View {
        ZStack {
            K.bg.ignoresSafeArea()
            Group {
                switch step {
                case .hello: hello
                case .goal: goalStep
                case .level: levelStep
                case .pick: pickStep
                }
            }
            .id(step)
            .transition(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .sheet(isPresented: $showRestore, onDismiss: {
            guard let c = pendingCode else { return }
            pendingCode = nil
            if (try? store.restore(c)) != nil { store.showToast("Fortschritt übernommen") }
        }) {
            RestoreSheet(onValid: { pendingCode = $0 }).environmentObject(store)
        }
    }

    private func go(_ s: Step) {
        forward = s.rawValue > step.rawValue
        Haptics.tap()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { step = s }
    }

    // MARK: Begrüßung

    private var hello: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(Array(DECO.enumerated()), id: \.offset) { _, d in
                    GeometryReader { g in
                        Text(d.0)
                            .font(rounded(d.3, .heavy))
                            .foregroundColor(K.pri.opacity(0.16))
                            .position(x: g.size.width * d.1 / 100, y: g.size.height * d.2 / 100)
                    }
                }
                Taler(mood: .cheer, size: 190)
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

    private func bar(_ p: Double, back: Step) -> some View {
        HStack(spacing: 14) {
            Button { go(back) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(K.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Zurück")
            Meter(value: p, color: K.ok, height: 16)
                .accessibilityHidden(true)
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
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
            bar(0.33, back: .hello)
            ScrollView {
                VStack(spacing: 12) {
                    say("Wie viel möchtest du täglich üben?", mood: .happy)
                        .padding(.bottom, 8)
                    ForEach(GOALS, id: \.xp) { g in
                        Choice(selected: goal == g.xp, action: {
                            goal = g.xp
                            Haptics.tap()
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
        VStack(spacing: 0) {
            bar(0.66, back: .goal)
            ScrollView {
                VStack(spacing: 12) {
                    say("Wo möchtest du einsteigen?", mood: .think)
                        .padding(.bottom, 8)
                    Choice(selected: false, action: { store.finishOnboarding(goal: goal, jumpTo: nil) }) {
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
    }

    private var pickStep: some View {
        VStack(spacing: 0) {
            bar(0.85, back: .level)
            ScrollView {
                VStack(spacing: 10) {
                    say("Wohin möchtest du springen? Im Test prüfen wir alles davor.", mood: .happy)
                        .padding(.bottom, 8)
                    ForEach(1 ..< Curriculum.units.count, id: \.self) { i in
                        let u = Curriculum.units[i]
                        Choice(selected: false, action: { store.finishOnboarding(goal: goal, jumpTo: i) }) {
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

/// Auswahlknopf im Einstieg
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
        .presentationDetents([.medium, .large])
    }
}
