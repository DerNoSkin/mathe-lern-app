import Charts
import KopfkapitalCore
import SwiftUI
import UIKit
import UserNotifications

// Profil: Statistik, XP-Verlauf, Einheiten, Erfolge, Einstellungen und Sicherung.
// Teile, die sich selten ändern, sind eigene Ansichten mit einfachen Werten (Equatable):
// SwiftUI überspringt sie, wenn sich im Store etwas anderes ändert (z. B. ein Hinweis unten).

/// Alles, was der Tab aus dem Lernstand rechnet. Vor allem der Sicherungscode (ganzer Stand als JSON) soll nicht
/// bei jedem Hinweis und jedem getippten Zeichen neu entstehen.
private struct ProfileData {
    let today: String
    let streak: Int
    let best: Int
    let shield: StreakInfo
    let total: Int
    let todayXP: Int
    let lessons: Int
    let perfect: Int
    let accuracy: Int?
    let since: String
    let week: [Int]
    let units: [Int]
    let got: [Bool]
    let gotCount: Int
    let code: String

    init(_ s: AppState, today: String) {
        self.today = today
        shield = s.streakInfo(today)
        streak = shield.run
        best = s.bestStreak
        total = s.totalXP
        todayXP = s.todayXP(today)
        lessons = s.lessonsDone
        perfect = s.perfect
        accuracy = s.lessonsDone > 0 ? wholePercent(s.accuracy) : nil
        since = Day.long(s.createdAt)
        week = (0 ..< 7).map { s.days[Day.add(today, $0 - 6)]?.xp ?? 0 }
        units = Curriculum.units.indices.map { wholePercent(s.unitProgress($0)) }
        let reached: [Bool] = Achievement.all.map { !(s.ach[$0.id] ?? "").isEmpty }
        got = reached
        gotCount = reached.filter { $0 }.count
        code = s.exportCode()
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var sync: SyncService
    @State private var memo = TabMemo<ProfileData>()
    /// Karten sind eingeblendet (nur beim ersten Erscheinen des Tabs)
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var code = ""
    @State private var restoreOpen = false
    @State private var confirmRestore = false
    @State private var confirmReset = false
    @State private var errorText: String?
    @State private var notifDenied = false
    /// Erlaubnis für Mitteilungen wird gerade erfragt: Schalter bleibt so lange an, statt zurückzuspringen
    @State private var reminderAsking = false
    /// Mitteilungen sind erlaubt. Ohne Erlaubnis (in den iPhone-Einstellungen entzogen oder Stand von einem anderen Gerät)
    /// kommt keine Erinnerung an – dann steht der Schalter auf „aus“.
    @State private var notifAllowed = true
    /// Kurzes Häkchen am Kopieren-Knopf
    @State private var copied = false
    @State private var copyTick = 0

    var body: some View {
        let d: ProfileData? = memo.refresh(store, .profile) { ProfileData($0, today: $1) }
        ScrollViewReader { proxy in
            page {
                if let d { overview(d) }

                SectionTitle(text: "Einstellungen")
                settings

                SectionTitle(text: "Abgleich mit der Web-App").id("sync")
                SyncSection()

                SectionTitle(text: "Sicherung")
                if let d { backup(d.code) }

                if let i = Installation.info {
                    SectionTitle(text: "Installation").id("installation")
                    ProfileInstallation(info: i)
                }

                Button(role: .destructive) { confirmReset = true } label: {
                    Label("Fortschritt zurücksetzen", systemImage: "trash")
                }
                .buttonStyle(GhostButtonStyle(fg: K.bad))
                .padding(.top, 8)

                Button { store.showNews() } label: {
                    (Text("Kopfkapital \(Installation.version) · ").font(.system(size: 13)).foregroundColor(K.ink2)
                        + Text("Was ist neu?").font(rounded(13)).foregroundColor(K.pri))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
            .onAppear {
                appeared = true
                checkPermission()
                // Vorführmodus: für Bildschirmfotos zu einem Abschnitt springen
                guard let a = Demo.profileAnchor else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo(a, anchor: .center) }
            }
        }
        // Zurück aus den iPhone-Einstellungen: Erlaubnis kann sich geändert haben
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in checkPermission() }
        .alert("Fortschritt übernehmen?", isPresented: $confirmRestore) {
            Button("Übernehmen") {
                // Erst den Dialog schließen lassen, sonst kann die Fehlermeldung nicht erscheinen
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { doRestore() }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Der Stand aus dem Code wird mit deinem aktuellen Fortschritt zusammengeführt. Dabei geht nichts verloren.")
        }
        .alert("Das hat nicht geklappt", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
        .alert("Fortschritt zurücksetzen?", isPresented: $confirmReset) {
            Button("Zurücksetzen", role: .destructive) {
                // Wie beim Übernehmen: Solange der Dialog noch schließt, könnte das Vollbild mit dem Einstieg nicht erscheinen
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.resetAll() }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch die Kopie, die eine Neuinstallation übersteht\(sync.connected ? ", und der Stand in der Web-App" : ""). Das lässt sich nicht rückgängig machen.")
        }
        .alert("Mitteilungen sind aus", isPresented: $notifDenied) {
            Button("Einstellungen öffnen") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Erlaube Mitteilungen für Kopfkapital in den iPhone-Einstellungen, damit die Erinnerung ankommt.")
        }
    }

    /// Kennzahlen, Wochendiagramm, Einheiten und Erfolge
    @ViewBuilder
    private func overview(_ d: ProfileData) -> some View {
        ProfileHeader(cheer: d.streak > 0, since: d.since)
            .entrance(appeared, index: 0)
        ProfileStats(streak: d.streak, best: d.best, total: d.total, todayXP: d.todayXP,
                     lessons: d.lessons, perfect: d.perfect, accuracy: d.accuracy)
            .equatable()
            .entrance(appeared, index: 1)
        ProfileShield(info: d.shield)
            .equatable()
            .entrance(appeared, index: 2)
        ProfileWeekChart(today: d.today, xps: d.week, goal: store.state.settings.goal)
            .equatable()
            .padding(.top, 4)
            .entrance(appeared, index: 2)
        Button { store.tab = .stats } label: {
            Label("Alle Statistiken ansehen", systemImage: "chart.bar.fill")
        }
        .buttonStyle(GhostButtonStyle(fg: K.pri))
        .entrance(appeared, index: 3)

        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Einheiten")
            ProfileUnits(progress: d.units)
                .equatable()
        }
        .entrance(appeared, index: 4)

        SectionTitle(text: "Erfolge", trailing: "\(d.gotCount) von \(d.got.count)")
        ProfileAchievements(got: d.got)
            .equatable()
    }

    /// Scrollender Rahmen des Tabs mit Kopfzeile
    private func page<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) { content() }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(K.bg)
        .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
    }

    // MARK: Einstellungen

    private var settings: some View {
        let s = store.state.settings
        let goalAnim: Animation? = reduceMotion ? nil : Motion.snappy
        let reminderOn: Bool = s.reminder && notifAllowed
        return VStack(spacing: 0) {
            ProfileSettingRow(icon: "target", title: "Tagesziel (XP)") {
                Picker("Tagesziel", selection: Binding(get: { s.goal }, set: { g in
                    guard g != store.state.settings.goal else { return }
                    Haptics.selection()
                    // Ring oben und Ziellinie im Diagramm gleiten zum neuen Ziel
                    withAnimation(goalAnim) { store.setGoal(g) }
                })) {
                    ForEach(GOALS.indices, id: \.self) { k in
                        Text("\(GOALS[k].xp)").tag(GOALS[k].xp)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 200)
            }
            Divider().padding(.leading, 54)
            ProfileSettingRow(icon: "speaker.wave.2.fill", title: "Töne") {
                Toggle("Töne", isOn: Binding(get: { s.sound }, set: { v in
                    store.state.settings.sound = v
                    store.commit()
                    // Keine eigene Vibration: Der Schalter von iOS gibt sie selbst
                    if v { SoundPlayer.shared.play(.ok) }
                }))
                .labelsHidden()
            }
            Divider().padding(.leading, 54)
            ProfileSettingRow(icon: "iphone.radiowaves.left.and.right", title: "Vibration") {
                Toggle("Vibration", isOn: Binding(get: { s.haptics }, set: { v in
                    store.state.settings.haptics = v
                    store.commit()
                    // Nach dem Einschalten einmal zur Probe spürbar (ausgeschaltet bleibt es still)
                    Haptics.bump()
                }))
                .labelsHidden()
            }
            Divider().padding(.leading, 54)
            ProfileSettingRow(icon: "bell.fill", title: "Tägliche Erinnerung") {
                Toggle("Tägliche Erinnerung", isOn: Binding(get: { reminderOn || reminderAsking }, set: { v in setReminder(v) }))
                    .labelsHidden()
            }
            if reminderOn {
                Divider().padding(.leading, 54)
                ProfileSettingRow(icon: "clock.fill", title: "Uhrzeit") {
                    DatePicker("Uhrzeit", selection: Binding(get: { reminderDate }, set: { d in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                        store.state.settings.reminderHour = c.hour ?? 19
                        store.state.settings.reminderMinute = c.minute ?? 0
                        store.commit()
                    }), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "de_DE"))
                }
            }
        }
        .tint(K.pri)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(K.line, lineWidth: 1))
    }

    private var reminderDate: Date {
        var dc = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        dc.hour = store.state.settings.reminderHour
        dc.minute = store.state.settings.reminderMinute
        return Calendar.current.date(from: dc) ?? Date()
    }

    private func setReminder(_ on: Bool) {
        guard on else {
            reminderAsking = false
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { store.state.settings.reminder = false }
            store.commit()
            return
        }
        guard !reminderAsking else { return }
        reminderAsking = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { reminderAnswered(ok) }
        }
    }

    private func reminderAnswered(_ ok: Bool) {
        // Inzwischen wieder ausgeschaltet? Dann nichts mehr tun.
        guard reminderAsking else { return }
        reminderAsking = false
        guard ok else {
            notifAllowed = false
            notifDenied = true
            return
        }
        withAnimation(Motion.pick(Motion.smooth, reduceMotion)) {
            notifAllowed = true
            store.state.settings.reminder = true
        }
        store.commit()
        let s = store.state.settings
        store.showToast("Erinnerung um \(String(format: "%02d:%02d", s.reminderHour, s.reminderMinute)) Uhr")
    }

    /// Sind Mitteilungen noch erlaubt? (nur nötig, wenn die Erinnerung an ist)
    private func checkPermission() {
        guard store.state.settings.reminder, !reminderAsking, !Demo.still else { return }
        UNUserNotificationCenter.current().getNotificationSettings { n in
            let st = n.authorizationStatus
            let ok = st != .denied && st != .notDetermined
            DispatchQueue.main.async {
                guard ok != notifAllowed, !reminderAsking else { return }
                withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { notifAllowed = ok }
            }
        }
    }

    // MARK: Sicherung

    private func backup(_ exportCode: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(K.pri)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(K.bg))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Dein Fortschritt wird auf diesem iPhone gespeichert. Auch wenn du die App löschst und hier neu installierst, ist er normalerweise wieder da.")
                        .font(.system(size: 15))
                        .foregroundColor(K.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Der Sicherungscode enthält deinen kompletten Fortschritt – für ein anderes Gerät oder zur Sicherheit. Bewahre ihn zum Beispiel in deinen Notizen auf.")
                        .font(.system(size: 13))
                        .foregroundColor(K.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.priSoft))
            HStack(spacing: 10) {
                Button { copyCode(exportCode) } label: {
                    // Text bleibt „Kopieren“ (Bedienhilfe/Oberflächentest), nur das Symbol wird kurz zum Häkchen
                    Label("Kopieren", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(GhostButtonStyle())
                ShareLink(item: exportCode, subject: Text("Kopfkapital-Sicherung"), message: Text("Mein Sicherungscode für Kopfkapital")) {
                    Label("Teilen", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GhostButtonStyle())
            }
            DisclosureGroup(isExpanded: $restoreOpen.animation(Motion.pick(Motion.smooth, reduceMotion))) {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $code)
                        .font(.system(size: 14, design: .monospaced))
                        .frame(height: 90)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(K.bg))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(K.line, lineWidth: 1.5))
                        .overlay(alignment: .topLeading) {
                            if code.isEmpty {
                                Text("KK1:…").font(.system(size: 14, design: .monospaced)).foregroundColor(K.ink3)
                                    .padding(.horizontal, 13).padding(.vertical, 16).allowsHitTesting(false)
                            }
                        }
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityLabel("Sicherungscode")
                    HStack(spacing: 10) {
                        PasteButton(payloadType: String.self) { items in
                            // Kann außerhalb des Hauptthreads ankommen
                            guard let t = items.first else { return }
                            DispatchQueue.main.async { code = t }
                        }
                        .labelStyle(.titleAndIcon)
                        .buttonBorderShape(.capsule)
                        .tint(K.pri)
                        Spacer()
                        Button("Fortschritt übernehmen") { confirmRestore = true }
                            .font(rounded(15))
                            .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.top, 10)
            } label: {
                Text("Sicherungscode einfügen").font(rounded(16)).foregroundColor(K.ink)
            }
            .tint(K.ink2)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        }
    }

    private func copyCode(_ c: String) {
        UIPasteboard.general.string = c
        Haptics.success()
        store.showToast("Sicherungscode kopiert")
        copyTick += 1
        let tick = copyTick
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { copied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            guard tick == copyTick else { return }
            withAnimation(Motion.fade) { copied = false }
        }
    }

    private func doRestore() {
        do {
            try store.restore(code)
            code = ""
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { restoreOpen = false }
            Haptics.success()
            store.showToast("Fortschritt übernommen")
            // Mit dem Code kann die Erinnerung eingeschaltet ankommen, ohne dass sie hier erlaubt ist
            checkPermission()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? "Der Code ist unvollständig oder beschädigt."
            Haptics.error()
        }
    }
}

// MARK: Installation

/// Nur bei kurzer Laufzeit (kostenlose Apple-ID, 7 Tage): bis wann die App läuft und was dann zu tun ist
private struct ProfileInstallation: View {
    let info: InstallationTerm.Info

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: info.urgent ? "exclamationmark.triangle.fill" : "calendar")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(info.urgent ? K.goldInk : K.pri)
                .frame(width: 34, height: 34)
                .background(Circle().fill(K.bg))
            VStack(alignment: .leading, spacing: 4) {
                Text(info.title).font(rounded(16)).foregroundColor(K.ink)
                Text("Gültig bis \(info.until). Danach startet die App erst wieder, wenn du sie vom Mac neu aufspielst – einfach darüber, ohne sie vorher zu löschen. Dein Fortschritt bleibt dabei erhalten.")
                    .font(.system(size: 14))
                    .foregroundColor(K.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(info.urgent ? K.goldSoft : K.bg2))
        .overlay(shape.strokeBorder(info.urgent ? K.gold : K.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Kopf und Kennzahlen

private struct ProfileHeader: View {
    let cheer: Bool
    let since: String

    var body: some View {
        HStack(spacing: 14) {
            Taler(mood: cheer ? .cheer : .happy, size: 88)
            VStack(alignment: .leading, spacing: 2) {
                Text("Dein Fortschritt").font(rounded(28)).foregroundColor(K.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                Text("Dabei seit \(since)").font(.system(size: 15)).foregroundColor(K.ink3)
            }
        }
    }
}

private struct ProfileStats: View, Equatable {
    let streak: Int
    let best: Int
    let total: Int
    let todayXP: Int
    let lessons: Int
    let perfect: Int
    /// Trefferquote in Prozent (nil: noch keine Lektion)
    let accuracy: Int?

    var body: some View {
        let accText: String = accuracy.map { "\($0)\u{00A0}%" } ?? "–"
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ProfileStatTile(label: "Lernserie", value: plural(streak, "Tag", "Tage"), sub: "Rekord: \(plural(best, "Tag", "Tage"))") {
                Image(systemName: "flame.fill").foregroundColor(K.flame)
            }
            ProfileStatTile(label: "Gesamt-XP", value: fmt(Double(total)), sub: "heute \(fmt(Double(todayXP))) XP") { Coin(size: 16) }
            ProfileStatTile(label: "Lektionen", value: fmt(Double(lessons)), sub: "\(fmt(Double(perfect))) davon fehlerfrei") {
                Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
            }
            ProfileStatTile(label: "Trefferquote", value: accText, sub: "aller Antworten") {
                Image(systemName: "target").foregroundColor(K.pri)
            }
        }
    }
}

/// Vorrat an Serienschutz: ein verpasster Tag beendet die Serie dann nicht
private struct ProfileShield: View, Equatable {
    let info: StreakInfo

    var body: some View {
        let next = info.next > 0 ? "Noch \(plural(info.next, "Lerntag", "Lerntage")) in Folge bis zum nächsten." : "Dein Vorrat ist voll."
        HStack(spacing: 14) {
            Image(systemName: "shield.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(K.pri))
            VStack(alignment: .leading, spacing: 2) {
                Text("Serienschutz").font(rounded(17)).foregroundColor(K.ink)
                Text("\(next) Verpasst du einen Tag, bleibt deine Serie damit bestehen.")
                    .font(.system(size: 14))
                    .foregroundColor(K.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(info.have)\(Text("/\(StreakInfo.maxShields)").font(rounded(15)).foregroundColor(K.ink3))")
                .font(rounded(24, .heavy))
                .foregroundColor(K.ink)
                .fixedSize()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Serienschutz: \(info.have) von \(StreakInfo.maxShields) vorhanden. \(next)")
    }
}

private struct ProfileStatTile<Icon: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    let value: String
    let sub: String
    @ViewBuilder var icon: Icon

    var body: some View {
        // Zahlen rollen beim Wechsel weich um; bei „Bewegung reduzieren“ nur Überblendung
        let change: ContentTransition = numberChange(reduceMotion)
        let anim: Animation = Motion.pick(Motion.smooth, reduceMotion)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                icon.font(.system(size: 14))
                Text(label).font(rounded(13, .semibold)).foregroundColor(K.ink3)
            }
            Text(value)
                .font(rounded(24, .heavy))
                .foregroundColor(K.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(change)
                .animation(anim, value: value)
            Text(sub)
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(change)
                .animation(anim, value: sub)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value), \(sub)")
    }
}

private struct ProfileSettingRow<Control: View>: View {
    let icon: String
    let title: String
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(K.pri))
                .accessibilityHidden(true)
            Text(title).font(rounded(16, .semibold)).foregroundColor(K.ink)
            Spacer(minLength: 8)
            control
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

// MARK: Einheiten

private struct ProfileUnits: View, Equatable {
    /// Fortschritt je Einheit in Prozent
    let progress: [Int]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Balken füllen sich beim ersten Erscheinen
    @State private var filled = false

    nonisolated static func == (a: ProfileUnits, b: ProfileUnits) -> Bool {
        a.progress == b.progress
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(progress.indices, id: \.self) { i in
                let p = progress[i]
                let title = Curriculum.units.indices.contains(i) ? Curriculum.units[i].title : ""
                let pct = "\(p)\u{00A0}%"
                let v: Double = filled || reduceMotion ? Double(p) / 100 : 0
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(rounded(14, .heavy))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(K.unit(i)))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title).font(rounded(15)).foregroundColor(K.ink)
                        Meter(value: v, color: K.unitInk(i), height: 8, animation: Motion.grow.delay(0.15))
                    }
                    Text(pct)
                        .font(rounded(14).monospacedDigit())
                        .foregroundColor(K.ink2)
                        .frame(width: 48, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Einheit \(i + 1), \(title): \(p) Prozent geschafft")
            }
        }
        .onAppear { filled = true }
    }
}

// MARK: Erfolge

private struct ProfileAchievements: View, Equatable {
    /// Erreicht? (gleiche Reihenfolge wie Achievement.all)
    let got: [Bool]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
            ForEach(Achievement.all.indices, id: \.self) { k in
                ProfileAchievementTile(a: Achievement.all[k], has: k < got.count && got[k], order: k)
            }
        }
    }
}

private struct ProfileAchievementTile: View {
    let a: Achievement
    let has: Bool
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Glanz läuft gerade
    @State private var shining = false
    /// Glanz schon gezeigt (nur einmal)
    @State private var shone = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: has ? sf(a.icon) : "lock.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(has ? K.gold2 : K.lockInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(has ? K.goldSoft : K.lock))
            VStack(alignment: .leading, spacing: 2) {
                Text(a.title).font(rounded(14)).foregroundColor(has ? K.ink : K.ink2)
                Text(a.desc).font(.system(size: 12)).foregroundColor(K.ink3).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(has ? K.goldSoft.opacity(0.5) : K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(has ? K.gold : K.line, lineWidth: has ? 2 : 1))
        .overlay {
            if shining {
                ProfileShine(delay: 0.1 + 0.08 * Double(order % 2))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(a.title): \(a.desc). \(has ? "Erreicht" : "Noch nicht erreicht")")
        .onAppear { shine() }
        .onChange(of: has) { _ in shine() }
    }

    /// Erreichte Erfolge bekommen beim ersten Erscheinen einmal einen kurzen Glanz
    /// (nicht bei „Bewegung reduzieren“, im Stromsparmodus und im Vorführmodus)
    private func shine() {
        guard has, !shone, !reduceMotion, !Energy.shared.saving, !Demo.still else { return }
        shone = true
        shining = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { shining = false }
    }
}

/// Heller Streifen, der einmal schräg über die Kachel läuft
private struct ProfileShine: View {
    let delay: Double
    @State private var run = false

    var body: some View {
        GeometryReader { g in
            let w: CGFloat = g.size.width
            let h: CGFloat = g.size.height
            let band: CGFloat = max(40, w * 0.35)
            let x: CGFloat = run ? w + band * 0.6 : -band * 1.6
            LinearGradient(colors: [Color.white.opacity(0), Color.white.opacity(0.55), Color.white.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: band, height: h * 2)
                .rotationEffect(.degrees(18))
                .offset(x: x, y: -h / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(Motion.draw.delay(delay)) { run = true }
        }
    }
}

// MARK: XP der letzten 7 Tage

private struct ProfileWeekChart: View, Equatable {
    let today: String
    /// XP der letzten 7 Tage, ältester Tag zuerst
    let xps: [Int]
    let goal: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: String?
    @State private var selTick = 0
    /// Balken wachsen beim ersten Erscheinen
    @State private var grown = false
    @State private var showTable = false

    nonisolated static func == (a: ProfileWeekChart, b: ProfileWeekChart) -> Bool {
        a.today == b.today && a.xps == b.xps && a.goal == b.goal
    }

    /// Alles, was ein Balken braucht – vorher berechnet, damit der Diagramm-Baukasten einfach bleibt
    private struct Bar: Identifiable {
        let id: String
        let xp: Int
        let shown: Int
        let label: String
        let color: Color
        let note: String?
        let boxed: Bool
        let align: Alignment
    }

    var body: some View {
        let t = today
        let bars = makeBars()
        // Kopfraum für „Tagesziel“ und die Werte über den Balken
        let highest: Int = max(goal, xps.max() ?? 0)
        let top: Int = niceMax(Int((Double(highest) / 0.85).rounded(.up)))
        let sum = xps.reduce(0, +)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("XP der letzten 7 Tage").font(rounded(17)).foregroundColor(K.ink)
                Spacer()
                Text("zusammen \(fmt(Double(sum))) XP").font(.system(size: 13)).foregroundColor(K.ink3)
            }
            Chart {
                ForEach(bars) { d in
                    BarMark(x: .value("Tag", d.id), y: .value("XP", d.shown), width: .ratio(0.55))
                        .foregroundStyle(d.color)
                        .cornerRadius(4)
                        .accessibilityLabel(d.label)
                        .accessibilityValue("\(d.xp) XP")
                        .annotation(position: .top, alignment: d.align, spacing: 3) {
                            if let note = d.note {
                                ProfileChartNote(text: note, boxed: d.boxed)
                            }
                        }
                }
                RuleMark(y: .value("Tagesziel", goal))
                    .foregroundStyle(K.gold2)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .annotation(position: .top, alignment: .leading, spacing: 2) {
                        Text("Tagesziel \(goal)").font(rounded(11, .heavy)).foregroundColor(K.goldInk)
                            .padding(.horizontal, 4)
                            .background(RoundedRectangle(cornerRadius: 4).fill(K.bg2))
                    }
                    .accessibilityLabel("Tagesziel")
                    .accessibilityValue("\(goal) XP")
            }
            .chartYScale(domain: 0 ... top)
            .chartYAxis {
                AxisMarks(position: .leading, values: [0, top / 2, top]) { v in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(K.line)
                    AxisValueLabel {
                        if let n = v.as(Int.self) { Text(fmt(Double(n))).font(.system(size: 11)).foregroundColor(K.ink3) }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { v in
                    AxisValueLabel {
                        if let d = v.as(String.self) {
                            Text(d == t ? "Heute" : Day.weekdays[Day.weekday(d)])
                                .font(rounded(12, d == t ? .heavy : .semibold))
                                .foregroundColor(d == t ? K.pri : K.ink3)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { g in
                    Rectangle().fill(Color.clear).contentShape(Rectangle())
                        .gesture(SpatialTapGesture().onEnded { v in
                            // Antippen zeigt den Wert eines Tages (Wischen bleibt fürs Scrollen frei)
                            let x = v.location.x - g[proxy.plotAreaFrame].origin.x
                            guard let d: String = proxy.value(atX: x) else { return }
                            select(d)
                        })
                }
            }
            .frame(height: 180)
            .animation(Motion.grow.delay(0.15), value: grown)
            DisclosureGroup("Als Tabelle anzeigen", isExpanded: $showTable.animation(Motion.pick(Motion.smooth, reduceMotion))) {
                VStack(spacing: 0) {
                    ForEach(bars) { d in
                        HStack {
                            Text(d.label).font(.system(size: 14)).foregroundColor(K.ink2)
                            Spacer()
                            Text("\(fmt(Double(d.xp))) XP").font(rounded(14).monospacedDigit()).foregroundColor(K.ink)
                        }
                        .padding(.vertical, 6)
                        .accessibilityElement(children: .combine)
                        Divider()
                    }
                }
                .padding(.top, 6)
            }
            .font(rounded(14, .semibold))
            .tint(K.ink2)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .onAppear { grown = true }
    }

    private func makeBars() -> [Bar] {
        let t = today
        let sel = selected
        let up: Bool = grown || reduceMotion
        return xps.indices.map { (k: Int) -> Bar in
            let id = Day.add(t, k - 6)
            let xp = xps[k]
            let isSel = sel == id
            let isToday = id == t
            let name = label(id)
            let note: String?
            if isSel {
                note = "\(fmt(Double(xp))) XP · \(name)"
            } else if sel == nil && isToday && xp > 0 && up {
                note = fmt(Double(xp))
            } else {
                note = nil
            }
            // Breites Etikett an den Rändern nach innen ausrichten, damit es nicht abgeschnitten wird
            let align: Alignment
            if !isSel {
                align = .center
            } else if k <= 1 {
                align = .leading
            } else if k >= xps.count - 2 {
                align = .trailing
            } else {
                align = .center
            }
            let color: Color = isToday ? K.pri : K.pri.opacity(isSel ? 0.85 : 0.45)
            return Bar(id: id, xp: xp, shown: up ? xp : 0, label: name, color: color, note: note, boxed: isSel, align: align)
        }
    }

    /// Tag antippen: Wert zeigen (nochmal antippen blendet ihn aus), nach 4 s verschwindet er von selbst
    private func select(_ d: String) {
        Haptics.selection()
        selTick += 1
        let tick = selTick
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { selected = selected == d ? nil : d }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard tick == selTick else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { selected = nil }
        }
    }

    /// „Mo, 14.12.“
    private func label(_ d: String) -> String {
        let p = d.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return d }
        return "\(Day.weekdays[Day.weekday(d)]), \(p[2]).\(p[1])."
    }

    private func niceMax(_ m: Int) -> Int {
        [10, 20, 30, 40, 60, 80, 100, 120, 160, 200, 300, 400, 600, 800, 1000].first { $0 >= m } ?? Int((Double(m) / 500).rounded(.up)) * 500
    }
}

/// Wert über einem Balken: heute schlicht, ausgewählt mit Hintergrund
private struct ProfileChartNote: View {
    let text: String
    let boxed: Bool

    var body: some View {
        let ph: CGFloat = boxed ? 6 : 0
        let pv: CGFloat = boxed ? 3 : 0
        let bg: Color = boxed ? K.bg : Color.clear
        Text(text)
            .font(rounded(12, .heavy))
            .foregroundColor(K.ink)
            .padding(.horizontal, ph)
            .padding(.vertical, pv)
            .background(RoundedRectangle(cornerRadius: 6).fill(bg))
            .fixedSize()
    }
}
