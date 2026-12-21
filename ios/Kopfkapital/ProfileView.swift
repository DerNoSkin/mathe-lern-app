import Charts
import KopfkapitalCore
import SwiftUI
import UIKit

// Profil: Statistik, XP-Verlauf, Einheiten, Erfolge, Einstellungen und Sicherung.

struct ProfileView: View {
    @EnvironmentObject var store: Store
    @State private var code = ""
    @State private var restoreOpen = false
    @State private var confirmRestore = false
    @State private var confirmReset = false
    @State private var errorText: String?
    @State private var notifDenied = false

    var body: some View {
        let s = store.state
        let st = s.streak()
        let n = s.lessonsDone
        let got = Achievement.all.filter { !(s.ach[$0.id] ?? "").isEmpty }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Taler(mood: st > 0 ? .cheer : .happy, size: 88)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dein Fortschritt").font(rounded(28)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                        Text("Dabei seit \(Day.long(s.createdAt))").font(.system(size: 15)).foregroundColor(K.ink3)
                    }
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    StatTile(label: "Lernserie", value: plural(st, "Tag", "Tage"), sub: "Rekord: \(plural(s.bestStreak, "Tag", "Tage"))") {
                        Image(systemName: "flame.fill").foregroundColor(K.flame)
                    }
                    StatTile(label: "Gesamt-XP", value: fmt(Double(s.totalXP)), sub: "heute \(s.todayXP()) XP") { Coin(size: 16) }
                    StatTile(label: "Lektionen", value: fmt(Double(n)), sub: "\(fmt(Double(s.perfect))) davon fehlerfrei") {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(K.ok)
                    }
                    StatTile(label: "Trefferquote", value: n > 0 ? "\(Int(jsRound(s.accuracy * 100)))\u{00A0}%" : "–", sub: "aller Antworten") {
                        Image(systemName: "target").foregroundColor(K.pri)
                    }
                }
                WeekChart()
                    .padding(.top, 4)

                SectionTitle(text: "Einheiten")
                ForEach(Curriculum.units.indices, id: \.self) { i in
                    let p = Int(jsRound(s.unitProgress(i) * 100))
                    HStack(spacing: 12) {
                        Text("\(i + 1)")
                            .font(rounded(14, .heavy))
                            .foregroundColor(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(K.unit(i)))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(Curriculum.units[i].title).font(rounded(15)).foregroundColor(K.ink)
                            Meter(value: Double(p) / 100, color: K.unit(i), height: 8)
                        }
                        Text("\(p)\u{00A0}%").font(rounded(14)).foregroundColor(K.ink2).frame(width: 48, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Einheit \(i + 1), \(Curriculum.units[i].title): \(p) Prozent geschafft")
                }

                SectionTitle(text: "Erfolge", trailing: "\(got) von \(Achievement.all.count)")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                    ForEach(Achievement.all) { a in
                        let has = !(s.ach[a.id] ?? "").isEmpty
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
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(has ? K.gold : K.line, lineWidth: has ? 2 : 1))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(a.title): \(a.desc). \(has ? "Erreicht" : "Noch nicht erreicht")")
                    }
                }

                SectionTitle(text: "Einstellungen")
                settings

                SectionTitle(text: "Sicherung")
                backup

                Button(role: .destructive) { confirmReset = true } label: {
                    Label("Fortschritt zurücksetzen", systemImage: "trash")
                }
                .buttonStyle(GhostButtonStyle(fg: K.bad))
                .padding(.top, 8)

                Text("Kopfkapital 1.0 · für iPhone")
                    .font(.system(size: 13))
                    .foregroundColor(K.ink3)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(K.bg)
        .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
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
            Button("Zurücksetzen", role: .destructive) { store.resetAll() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle Lektionen, XP, Serien und Erfolge werden gelöscht. Das lässt sich nicht rückgängig machen.")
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

    // MARK: Einstellungen

    private var settings: some View {
        let s = store.state.settings
        return VStack(spacing: 0) {
            SettingRow(icon: "target", title: "Tagesziel (XP)") {
                Picker("Tagesziel", selection: Binding(get: { s.goal }, set: { store.setGoal($0) })) {
                    ForEach(GOALS, id: \.xp) { g in Text("\(g.xp)").tag(g.xp) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 200)
            }
            Divider().padding(.leading, 50)
            SettingRow(icon: "speaker.wave.2.fill", title: "Töne") {
                Toggle("Töne", isOn: Binding(get: { s.sound }, set: { v in
                    store.state.settings.sound = v
                    store.commit()
                    if v { SoundPlayer.shared.play(.ok) }
                }))
                .labelsHidden()
            }
            Divider().padding(.leading, 50)
            SettingRow(icon: "iphone.radiowaves.left.and.right", title: "Vibration") {
                Toggle("Vibration", isOn: Binding(get: { s.haptics }, set: { v in
                    store.state.settings.haptics = v
                    store.commit()
                    Haptics.bump()
                }))
                .labelsHidden()
            }
            Divider().padding(.leading, 50)
            SettingRow(icon: "bell.fill", title: "Tägliche Erinnerung") {
                Toggle("Tägliche Erinnerung", isOn: Binding(get: { s.reminder }, set: { v in setReminder(v) }))
                    .labelsHidden()
            }
            if s.reminder {
                Divider().padding(.leading, 50)
                SettingRow(icon: "clock.fill", title: "Uhrzeit") {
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
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(K.line, lineWidth: 1))
    }

    private var reminderDate: Date {
        var dc = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        dc.hour = store.state.settings.reminderHour
        dc.minute = store.state.settings.reminderMinute
        return Calendar.current.date(from: dc) ?? Date()
    }

    private func setReminder(_ on: Bool) {
        guard on else {
            store.state.settings.reminder = false
            store.commit()
            return
        }
        Task { @MainActor in
            let ok = await Reminder.requestPermission()
            if ok {
                store.state.settings.reminder = true
                store.commit()
                store.showToast("Erinnerung um \(String(format: "%02d:%02d", store.state.settings.reminderHour, store.state.settings.reminderMinute)) Uhr")
            } else {
                notifDenied = true
            }
        }
    }

    // MARK: Sicherung

    private var backup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "iphone").foregroundColor(K.pri).padding(.top, 2)
                Text("Dein Fortschritt wird auf diesem iPhone gespeichert. Mit dem Sicherungscode nimmst du ihn auf ein anderes Gerät mit – auch in die Web-Version.")
                    .font(.system(size: 15))
                    .foregroundColor(K.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(K.priSoft))
            Text("Der Sicherungscode enthält deinen kompletten Fortschritt – bewahre ihn zum Beispiel in deinen Notizen auf.")
                .font(.system(size: 14))
                .foregroundColor(K.ink3)
            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = store.state.exportCode()
                    Haptics.success()
                    store.showToast("Sicherungscode kopiert")
                } label: {
                    Label("Kopieren", systemImage: "doc.on.doc")
                }
                .buttonStyle(GhostButtonStyle())
                ShareLink(item: store.state.exportCode(), subject: Text("Kopfkapital-Sicherung"), message: Text("Mein Sicherungscode für Kopfkapital")) {
                    Label("Teilen", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GhostButtonStyle())
            }
            DisclosureGroup(isExpanded: $restoreOpen) {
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
                            if let t = items.first { code = t }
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
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 1))
        }
    }

    private func doRestore() {
        do {
            try store.restore(code)
            code = ""
            restoreOpen = false
            Haptics.success()
            store.showToast("Fortschritt übernommen")
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? "Der Code ist unvollständig oder beschädigt."
            Haptics.error()
        }
    }
}

private struct StatTile<Icon: View>: View {
    let label: String
    let value: String
    let sub: String
    @ViewBuilder var icon: Icon

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                icon.font(.system(size: 14))
                Text(label).font(rounded(13, .semibold)).foregroundColor(K.ink3)
            }
            Text(value).font(rounded(24, .heavy)).foregroundColor(K.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(sub).font(.system(size: 13)).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(K.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value), \(sub)")
    }
}

private struct SettingRow<Control: View>: View {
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
            Text(title).font(rounded(16, .semibold)).foregroundColor(K.ink)
            Spacer(minLength: 8)
            control
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

// MARK: XP der letzten 7 Tage

private struct WeekChart: View {
    @EnvironmentObject var store: Store
    @State private var selected: String?
    @State private var showTable = false

    private struct Day7: Identifiable {
        let id: String
        let xp: Int
    }

    var body: some View {
        let s = store.state
        let t = Day.str()
        let days = (0 ..< 7).map { Day.add(t, $0 - 6) }
        let data = days.map { Day7(id: $0, xp: s.days[$0]?.xp ?? 0) }
        let goal = s.settings.goal
        let top = niceMax(max(goal, data.map(\.xp).max() ?? 0))
        let sum = data.reduce(0) { $0 + $1.xp }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("XP der letzten 7 Tage").font(rounded(17)).foregroundColor(K.ink)
                Spacer()
                Text("zusammen \(fmt(Double(sum))) XP").font(.system(size: 13)).foregroundColor(K.ink3)
            }
            Chart {
                ForEach(data) { d in
                    BarMark(x: .value("Tag", d.id), y: .value("XP", d.xp), width: .ratio(0.55))
                        .foregroundStyle(d.id == t ? K.pri : K.pri.opacity(selected == d.id ? 0.85 : 0.45))
                        .cornerRadius(4)
                        .accessibilityLabel(label(d.id))
                        .accessibilityValue("\(d.xp) XP")
                        .annotation(position: .top, spacing: 3) {
                            if selected == d.id || (selected == nil && d.id == t && d.xp > 0) {
                                Text(selected == d.id ? "\(d.xp) XP · \(label(d.id))" : "\(d.xp)")
                                    .font(rounded(12, .heavy))
                                    .foregroundColor(K.ink)
                                    .padding(.horizontal, selected == d.id ? 6 : 0)
                                    .padding(.vertical, selected == d.id ? 3 : 0)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(selected == d.id ? K.bg : .clear))
                                    .fixedSize()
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
                            selected = d
                            Haptics.tap()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                if selected == d { selected = nil }
                            }
                        })
                }
            }
            .frame(height: 180)
            DisclosureGroup("Als Tabelle anzeigen", isExpanded: $showTable) {
                VStack(spacing: 0) {
                    ForEach(data) { d in
                        HStack {
                            Text(label(d.id)).font(.system(size: 14)).foregroundColor(K.ink2)
                            Spacer()
                            Text("\(d.xp) XP").font(rounded(14)).foregroundColor(K.ink)
                        }
                        .padding(.vertical, 6)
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
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(K.line, lineWidth: 1))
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
