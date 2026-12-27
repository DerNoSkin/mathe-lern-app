import KopfkapitalCore
import SwiftUI

/// Blatt „Eigenes Training“: Länge, Schwierigkeit und Themen wählen
struct CustomTrainingView: View {
    /// Angefangene Auswahl: bleibt erhalten, wenn das Blatt ohne Start zugeht
    private static var draft: TrainingChoice?

    private struct Started: Identifiable {
        /// Nummer der Einheit
        let id: Int
        /// Begonnene Themen
        let ids: [String]
    }

    private let s: AppState
    private let groups: [Started]
    private let presets: [TrainingChoice.Preset]
    private let onStart: (TrainingChoice) -> Void
    @State private var choice: TrainingChoice
    @State private var open: Set<Int> = []
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(store: Store, onStart: @escaping (TrainingChoice) -> Void) {
        let state = store.state
        let started = Set(state.startedSkills)
        s = state
        groups = Curriculum.units.map { u in Started(id: u.index, ids: u.skills.map(\.id).filter { started.contains($0) }) }.filter { !$0.ids.isEmpty }
        presets = started.count > 1 ? TrainingChoice.presets(state) : []
        self.onStart = onStart
        _choice = State(initialValue: Self.draft?.checked(state) ?? store.customChoice?.checked(state) ?? TrainingChoice.first(state))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        settings
                        topics(proxy)
                    }
                    .padding(20)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .background(K.sheet.ignoresSafeArea())
            .navigationTitle(tr("Eigenes Training"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Schließen")) { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: Länge und Schwierigkeit

    @ViewBuilder
    private var settings: some View {
        HStack(spacing: 14) {
            Text(tr("Aufgaben")).font(rounded(16)).foregroundColor(K.ink)
            Spacer(minLength: 0)
            Picker(tr("Aufgaben"), selection: Binding(get: { choice.count }, set: { change(count: $0) })) {
                ForEach(TrainingChoice.counts, id: \.self) { n in Text("\(n)").tag(n) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 190)
        }
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Schwierigkeit")).font(rounded(16)).foregroundColor(K.ink)
            Picker(tr("Schwierigkeit"), selection: Binding(get: { choice.mode }, set: { change(mode: $0) })) {
                ForEach(TrainingChoice.Mode.allCases, id: \.self) { m in Text(m.title).tag(m) }
            }
            .pickerStyle(.segmented)
            Text(choice.mode.hint + (choice.xp(s) < choice.count ? " " + tr("Dafür gibt es die halben XP.") : ""))
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Themen

    @ViewBuilder
    private func topics(_ proxy: ScrollViewProxy) -> some View {
        SectionTitle(text: tr("Themen"), trailing: tr("\(choice.skills.count) gewählt"))
        if !presets.isEmpty {
            // Auf schmalen iPhones passen nicht alle drei nebeneinander
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips(presets) }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) { chips(Array(presets.prefix(2))) }
                    HStack(spacing: 8) { chips(Array(presets.dropFirst(2))) }
                }
            }
        }
        VStack(spacing: 8) {
            ForEach(groups) { g in
                unit(g, isOpen: open.contains(g.id)) { fold(g.id, proxy) }
                    .id("pu-\(g.id)")
            }
        }
        if s.startedSkills.count < Curriculum.allSkills.count {
            Text(tr("Weitere Themen kommen dazu, sobald du sie im Lernpfad begonnen hast."))
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func chips(_ list: [TrainingChoice.Preset]) -> some View {
        ForEach(list) { p in
            let on: Bool = p.skills == choice.skills
            Button { change(on ? [] : Set(p.skills)) } label: {
                Text(p.title)
                    .font(rounded(14, .semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(on ? K.pri : K.ink2)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(Capsule().fill(on ? K.priSoft : K.bg2))
                    .overlay(Capsule().strokeBorder(on ? K.pri : K.line, lineWidth: 1.5))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    /// Eine Einheit: Antippen wählt sie ganz, der Pfeil zeigt die einzelnen Themen
    private func unit(_ g: Started, isOpen: Bool, onFold: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let title: String = tr(Curriculum.units[g.id].title)
        let n: Int = g.ids.filter { choice.skills.contains($0) }.count
        let all: Bool = n == g.ids.count
        let part: String = n > 0 && !all ? tr("\(n) von \(g.ids.count) Themen") : counted(g.ids.count, "Thema", "Themen")
        let insert: AnyTransition = reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: AnyTransition.offset(y: -8))
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button { pick(g.ids, on: !all) } label: {
                    row(all ? "checkmark.circle.fill" : n > 0 ? "minus.circle.fill" : "circle", g.id, on: n > 0) {
                        Text(title).font(rounded(16)).foregroundColor(K.ink)
                        Text(part).font(rounded(13, .semibold)).foregroundColor(K.ink3)
                    }
                    .frame(minHeight: 56)
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(all ? .isSelected : [])
                Button(action: onFold) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(K.ink3)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .frame(width: 52)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("%a: einzelne Themen", title))
                .accessibilityValue(isOpen ? tr("aufgeklappt") : tr("zugeklappt"))
            }
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(g.ids, id: \.self) { id in
                        let on: Bool = choice.skills.contains(id)
                        Button { pick([id], on: !on) } label: {
                            row(on ? "checkmark.circle.fill" : "circle", g.id, on: on) {
                                Text(tr(Curriculum.skill(id).title)).font(rounded(16, .semibold)).foregroundColor(K.ink)
                            }
                            .frame(minHeight: 48)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .overlay(alignment: .top) { K.line.frame(height: 1).padding(.leading, 50) }
                    }
                }
                .transition(.asymmetric(insertion: insert, removal: AnyTransition.opacity.animation(Motion.fade)))
            }
        }
        .background(shape.fill(K.bg2))
        .overlay(shape.strokeBorder(K.line, lineWidth: 1))
        .clipShape(shape)
    }

    /// Haken und Text einer Zeile
    private func row<Texts: View>(_ symbol: String, _ unit: Int, on: Bool, @ViewBuilder _ texts: () -> Texts) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 23))
                .foregroundColor(on ? K.unitInk(unit) : K.ink3)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) { texts() }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 14)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    // MARK: Start

    private var footer: some View {
        Button { start() } label: {
            if choice.skills.isEmpty {
                Text(tr("Wähle mindestens ein Thema"))
            } else {
                HStack { Text(tr("\(choice.count) Aufgaben starten")); XPTag(xp: choice.xp(s)) }
            }
        }
        .buttonStyle(ChunkyButtonStyle())
        .disabled(choice.skills.isEmpty)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(K.sheet)
        .overlay(alignment: .top) { K.line.frame(height: 1) }
    }

    private func start() {
        Self.draft = nil
        onStart(choice)
    }

    // MARK: Auswahl ändern

    private func change(_ skills: Set<String>? = nil, count: Int? = nil, mode: TrainingChoice.Mode? = nil) {
        Haptics.selection()
        choice = TrainingChoice(s, skills ?? Set(choice.skills), count: count ?? choice.count, mode: mode ?? choice.mode)
        Self.draft = choice
    }

    private func pick(_ ids: [String], on: Bool) {
        change(on ? Set(choice.skills).union(ids) : Set(choice.skills).subtracting(ids))
    }

    private func fold(_ i: Int, _ proxy: ScrollViewProxy) {
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { open.formSymmetricDifference([i]) }
        guard open.contains(i) else { return }
        // Ragt der Inhalt unten aus dem Bild, gleitet die Liste gerade so weit nach, dass er sichtbar ist
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard open.contains(i) else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { proxy.scrollTo("pu-\(i)") }
        }
    }
}
