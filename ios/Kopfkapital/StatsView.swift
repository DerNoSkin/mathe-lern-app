import Charts
import KopfkapitalCore
import SwiftUI

// Statistik: Lernzeit, Trefferquote und Tempo im Verlauf, Vergleich mit dem Zeitraum davor,
// Fortschritt im Lernpfad mit Prognose, Verbesserung pro Thema, Stärken und Schwächen,
// Einheiten, Lernkalender, Tageszeiten und Rekorde. Die Zahlen kommen fertig aus dem Kern (Stats.swift).

/// Fertig gerechnete Werte eines Tabs. Alle fünf Tabs bleiben am Leben und bauen sich bei jeder Änderung im Store
/// neu auf, auch verdeckt. Gerechnet wird deshalb nur, solange der Tab zu sehen ist und sich Lernstand oder Tag
/// geändert haben; sonst bleiben die letzten Werte stehen. (Klasse in @State: Merken zeichnet nichts neu.)
/// Manche Werte enthalten fertige Texte (Tageszeiten, Achsen): Auch eine andere Sprache rechnet neu.
final class TabMemo<Value> {
    private(set) var value: Value?
    /// Nummer der Berechnung – Ansichten vergleichen nur sie statt aller Werte
    private(set) var rev = 0
    private var state: AppState?
    private var today = ""
    private var lang = Lang.de

    func refresh(_ store: Store, _ tab: Tab, _ make: (AppState, String) -> Value) -> Value? {
        guard store.tab == tab, store.screen == nil else { return value }
        let t = Day.str()
        // Der Vergleich ist billig: Unveränderte Wörterbücher teilen sich den Speicher
        if value != nil && today == t && lang == I18n.lang && state == store.state { return value }
        state = store.state
        today = t
        lang = I18n.lang
        value = make(store.state, t)
        rev += 1
        return value
    }
}

/// Alle Zahlen der Statistik für einen Lernstand. Die Zeiträume folgen erst, wenn sie gewählt werden.
private final class StatsData {
    let today: String
    let empty: Bool
    let goal: Int
    let path: PathStats
    let forecast: Forecast?
    let improvement: Improvement?
    let trends: [SkillTrend]
    let strong: [SkillStat]
    let weak: [SkillStat]
    let units: [UnitStat]
    let weeks: [[CalendarDay]]
    let parts: [DayPart]
    let records: Records
    /// Letzte Woche mit Lerntagen (ihr Montag)
    let week: String?
    private let state: AppState
    private var periods: [StatsRange: StatsPeriod] = [:]

    init(_ s: AppState, today: String) {
        self.today = today
        state = s
        empty = s.lessonsDone == 0
        goal = s.settings.goal
        path = s.pathStats
        forecast = s.forecast(today: today)
        improvement = s.improvement()
        trends = s.skillTrends
        strong = s.strengths()
        weak = s.weaknesses()
        units = s.unitStats.filter { $0.answers > 0 }
        weeks = s.activityCalendar(weeks: 16, today: today)
        parts = s.dayParts
        records = s.records
        week = s.lastWeek(today: today)
    }

    func period(_ r: StatsRange) -> StatsPeriod {
        if let p = periods[r] { return p }
        let p = StatsPeriod(sum: state.summary(r, today: today), points: state.series(r, today: today))
        periods[r] = p
        return p
    }
}

private struct StatsPeriod {
    let sum: PeriodSummary
    let points: [StatPoint]
}

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var range: StatsRange = .week
    @State private var memo = TabMemo<StatsData>()

    var body: some View {
        let d: StatsData? = memo.refresh(store, .stats) { StatsData($0, today: $1) }
        StatsPage(rev: memo.rev, range: range, d: d, store: store, selection: $range)
            .equatable()
    }
}

/// Inhalt des Tabs: wird nur neu aufgebaut, wenn neu gerechnet oder ein anderer Zeitraum gewählt wurde
private struct StatsPage: View, Equatable {
    let rev: Int
    let range: StatsRange
    let d: StatsData?
    let store: Store
    let selection: Binding<StatsRange>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Karten sind eingeblendet (nur beim ersten Erscheinen des Tabs)
    @State private var appeared = false

    nonisolated static func == (a: StatsPage, b: StatsPage) -> Bool { a.rev == b.rev && a.range == b.range }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("Statistik")).font(rounded(32)).foregroundColor(K.ink).accessibilityAddTraits(.isHeader)
                    if let d {
                        if d.empty {
                            StatsEmpty { store.tab = .learn }
                                .entrance(appeared)
                        } else {
                            content(d, d.period(range))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(K.bg)
            .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: "Kopfkapital") }
            .onAppear {
                appeared = true
                // Vorführmodus: für Bildschirmfotos zu einem Abschnitt springen
                guard let a = Demo.statsAnchor else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo(a, anchor: .top) }
            }
        }
    }

    @ViewBuilder
    private func content(_ d: StatsData, _ p: StatsPeriod) -> some View {
        Text(tr("Wie viel du lernst, wie sicher und wie schnell du rechnest – und wie du besser wirst."))
            .font(.system(size: 16))
            .foregroundColor(K.ink2)
        Picker(tr("Zeitraum"), selection: selection.animation(Motion.pick(Motion.smooth, reduceMotion))) {
            ForEach(StatsRange.allCases) { r in
                Text(r.title).tag(r)
            }
        }
        .pickerStyle(.segmented)
        .padding(.vertical, 2)

        StatsKPIs(range: range, sum: p.sum, today: d.today)
            .entrance(appeared, index: 0)
        if let from = d.week {
            WeekRow(store: store, from: from)
                .entrance(appeared, index: 1)
        }
        StatsTimeChart(range: range, points: p.points, today: d.today)
            .equatable()
            .entrance(appeared, index: 1)
            .id("charts")
        StatsTrendChart(kind: .accuracy, range: range, points: p.points, total: p.sum.now)
            .equatable()
            .entrance(appeared, index: 2)
        StatsTrendChart(kind: .speed, range: range, points: p.points, total: p.sum.now)
            .equatable()
            .entrance(appeared, index: 3)
        StatsSections(rev: rev, d: d) { store.practice($0) }
            .equatable()
            .entrance(appeared, index: 4)
    }
}

/// Alles, was nicht vom Zeitraum abhängt: bleibt beim Umschalten unberührt
private struct StatsSections: View, Equatable {
    let rev: Int
    let d: StatsData
    let practice: (String) -> Void

    nonisolated static func == (a: StatsSections, b: StatsSections) -> Bool { a.rev == b.rev }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: tr("Fortschritt")).id("progress")
            StatsProgress(path: d.path, forecast: d.forecast, goal: d.goal)

            SectionTitle(text: tr("Verbesserung"))
            StatsImprovement(overall: d.improvement, trends: d.trends, today: d.today)

            SectionTitle(text: tr("Stärken & Schwächen")).id("skills")
            StatsSkills(strong: d.strong, weak: d.weak, practice: practice)

            if !d.units.isEmpty {
                SectionTitle(text: tr("Einheiten"), trailing: tr("Trefferquote"))
                StatsUnits(units: d.units)
            }
            more
        }
    }

    @ViewBuilder private var more: some View {
        SectionTitle(text: tr("Lernkalender")).id("calendar")
        StatsCalendar(weeks: d.weeks, today: d.today)
            .equatable()

        if d.parts.contains(where: { $0.lessons > 0 }) {
            SectionTitle(text: tr("Wann du lernst"))
            StatsDayParts(parts: d.parts)
        }

        SectionTitle(text: tr("Rekorde")).id("records")
        StatsRecords(r: d.records, today: d.today)
    }
}

// MARK: Hilfen

/// Ganze Prozent. 100 nur, wenn wirklich alles stimmt, und 0 nur, wenn nichts stimmt (249 von 250 sind 99 %).
func wholePercent(_ v: Double) -> Int {
    let n = Int(jsRound(v * 100))
    if n >= 100 && v < 1 { return 99 }
    if n <= 0 && v > 0 { return 1 }
    return n
}

/// 0,873 → "87 %"
private func pct(_ v: Double) -> String { tr("\(wholePercent(v))\(NB)%") }

/// Zahlen rollen beim Wechsel weich um; bei „Bewegung reduzieren“ nur Überblendung
func numberChange(_ reduceMotion: Bool) -> ContentTransition {
    reduceMotion ? ContentTransition.opacity : ContentTransition.numericText()
}

/// "18.12." – mit Jahr, wenn es nicht das laufende ist ("18.12.2025")
private func shortDay(_ day: String, _ today: String) -> String {
    day.prefix(4) == today.prefix(4) ? Day.short(day) : Day.shortYear(day)
}

/// Zeitspanne: "15.11.–19.11.", bei einem einzigen Tag nur "15.11."
private func shortSpan(_ from: String, _ to: String, _ today: String) -> String {
    from == to ? shortDay(from, today) : "\(shortDay(from, today))–\(shortDay(to, today))"
}

/// Beschriftung der Lernzeit-Achse: Minuten, bei langen Zeiten Stunden (statt „1.200 Min.“)
private func axisTime(_ min: Double, _ top: Double) -> String {
    top >= 120 ? tr("\(one(min / 60))\(NB)Std.") : tr("\(fmt(min))\(NB)Min.")
}

/// Kommazahl mit höchstens einer Nachkommastelle, deutsch geschrieben (für `tr`): 2.0 → "2", 2.46 → "2,5"
private func one(_ v: Double) -> String { fmt(jsRound(v * 10) / 10) }

/// „in 3 Tagen“, „in 5 Wochen“, „in 4 Monaten“
private func inTime(_ days: Int) -> String {
    if days <= 1 { return tr("in 1 Tag") }
    if days < 14 { return tr("in \(days) Tagen") }
    if days < 60 { return tr("in \(Int(jsRound(Double(days) / 7))) Wochen") }
    if days < 730 { return tr("in \(Int(jsRound(Double(days) / 30.4))) Monaten") }
    return tr("in \(one(Double(days) / 365)) Jahren")
}

/// Kleinster passender Endwert einer Achse
private func niceTop(_ v: Double, _ steps: [Double]) -> Double {
    if let s = steps.first(where: { $0 >= v }) { return s }
    let last = steps.last ?? 1
    return (v / last).rounded(.up) * last
}

/// Achsenbeschriftungen: alle bei wenigen Punkten, sonst etwa fünf, vom neuesten aus gezählt
private func axisIDs(_ points: [StatPoint]) -> [String] {
    // Ein englisches Datum („14 Dec“, mit geschütztem Leerzeichen) ist breiter: Davon passen keine sieben nebeneinander
    let wide: Bool = points.first?.label.contains(NB) ?? false
    if points.count <= (wide ? 5 : 7) { return points.map(\.id) }
    let step = Int((Double(points.count) / 5).rounded(.up))
    return stride(from: points.count - 1, through: 0, by: -step).map { points[$0].id }
}

/// Unsichtbare Fläche über dem Diagramm: Antippen wählt einen Punkt (Wischen bleibt fürs Scrollen frei)
private struct StatsTapLayer: View {
    let proxy: ChartProxy
    let pick: (String) -> Void

    var body: some View {
        GeometryReader { g in
            Rectangle().fill(Color.clear).contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { v in
                    let x = v.location.x - g[proxy.plotAreaFrame].origin.x
                    if let id: String = proxy.value(atX: x) { pick(id) }
                })
        }
    }
}

/// Auswahl im Diagramm: antippen zeigt den Wert, nochmal antippen oder nach 4 s wieder aus.
/// Sie gilt nur für den Zeitraum, in dem getippt wurde (Tage und Wochen können dieselbe Kennung haben).
private struct StatsSelection {
    var id: String?
    var tick = 0
    private var range: StatsRange?

    init() {}

    func active(in r: StatsRange) -> String? { range == r ? id : nil }

    mutating func toggle(_ new: String, in r: StatsRange) -> Int {
        tick += 1
        id = active(in: r) == new ? nil : new
        range = r
        return tick
    }
}

/// Veränderung gegenüber dem Zeitraum davor
struct StatsDelta: Equatable {
    let text: String
    let spoken: String
    /// 1 = mehr, −1 = weniger, 0 = gleich
    let dir: Int
    /// true = gut (grün), false = schlechter (rot), nil = neutral
    let good: Bool?

    static var same: StatsDelta { StatsDelta(text: tr("wie davor"), spoken: tr("gleich wie davor"), dir: 0, good: nil) }

    /// Menge (Zeit, Aufgaben, Lektionen, Tage): mehr ist gut, weniger nur neutral
    static func amount(_ now: Int, _ before: Int?, _ show: (Int) -> String) -> StatsDelta? {
        guard let before else { return nil }
        let d = now - before
        if d == 0 { return .same }
        let t = show(abs(d))
        let spoken: String = d > 0 ? tr("%a mehr als davor", t) : tr("%a weniger als davor", t)
        return StatsDelta(text: (d > 0 ? "+" : "−") + t, spoken: spoken, dir: d > 0 ? 1 : -1, good: d > 0 ? true : nil)
    }

    /// Trefferquote in Prozentpunkten
    static func accuracy(_ now: Double?, _ before: Double?) -> StatsDelta? {
        guard let now, let before else { return nil }
        // Aus den gerundeten Prozentwerten, damit „65 % → 87 %“ auch „+22 Pkt.“ ergibt
        let pp = wholePercent(now) - wholePercent(before)
        if pp == 0 { return .same }
        let n = abs(pp)
        let spoken: String = pp > 0 ? tr("\(n) Prozentpunkte besser als davor") : tr("\(n) Prozentpunkte schlechter als davor")
        return StatsDelta(text: (pp > 0 ? "+" : "−") + tr("\(n)\(NB)Pkt."), spoken: spoken, dir: pp > 0 ? 1 : -1, good: pp > 0)
    }

    /// Antwortzeit: weniger ist besser
    static func speed(_ now: Double?, _ before: Double?) -> StatsDelta? {
        guard let now, let before else { return nil }
        // In Zehntelsekunden wie angezeigt, damit „9,6 s → 6,5 s“ auch „−3,1 s“ ergibt
        let d = (jsRound(now / 100) - jsRound(before / 100)) * 100
        if d == 0 { return .same }
        let t = seconds(abs(d))
        let spoken: String = d < 0 ? tr("%a schneller als davor", t) : tr("%a langsamer als davor", t)
        return StatsDelta(text: (d > 0 ? "+" : "−") + t, spoken: spoken, dir: d > 0 ? 1 : -1, good: d < 0)
    }
}

private struct StatsDeltaChip: View {
    let delta: StatsDelta

    var body: some View {
        let color: Color = delta.good == true ? K.okInk : (delta.good == false ? K.badInk : K.ink3)
        let icon: String = delta.dir > 0 ? "arrow.up" : (delta.dir < 0 ? "arrow.down" : "equal")
        HStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            Text(delta.text).font(rounded(13, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundColor(color)
    }
}

/// Wertetabelle unter einem Diagramm (für VoiceOver und zum genauen Ablesen)
private struct StatsTable: View {
    struct Row: Identifiable {
        let id: String
        let label: String
        let value: String
    }

    let rows: [Row]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open = false

    var body: some View {
        DisclosureGroup(tr("Als Tabelle anzeigen"), isExpanded: $open.animation(Motion.pick(Motion.smooth, reduceMotion))) {
            VStack(spacing: 0) {
                ForEach(rows) { r in
                    HStack {
                        Text(r.label).font(.system(size: 14)).foregroundColor(K.ink2)
                        Spacer()
                        Text(r.value).font(rounded(14).monospacedDigit()).foregroundColor(K.ink)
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
}

/// Kopf eines Diagramms: Titel, großer Wert und Erklärung (bei Auswahl: Wert des gewählten Tags)
private struct StatsChartHeader: View {
    let title: String
    let value: String
    let caption: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(rounded(17)).foregroundColor(K.ink)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(rounded(24, .heavy))
                    .foregroundColor(K.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(numberChange(reduceMotion))
                Text(caption)
                    .font(.system(size: 13))
                    .foregroundColor(K.ink3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Leer

private struct StatsEmpty: View {
    let go: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Taler(mood: .think, size: 120)
            Text(tr("Noch keine Statistik")).font(rounded(22)).foregroundColor(K.ink).multilineTextAlignment(.center)
            Text(tr("Schließe deine erste Lektion ab – dann siehst du hier deine Lernzeit, deine Trefferquote, dein Tempo und wie du besser wirst."))
                .font(.system(size: 16))
                .foregroundColor(K.ink2)
                .multilineTextAlignment(.center)
            Button(tr("Zur ersten Lektion"), action: go)
                .buttonStyle(ChunkyButtonStyle())
                .padding(.top, 6)
        }
        .padding(.top, 30)
        .frame(maxWidth: .infinity)
    }
}

// MARK: Kennzahlen

private struct StatsKPIs: View {
    let range: StatsRange
    let sum: PeriodSummary
    let today: String

    var body: some View {
        let n = sum.now
        let b = sum.before
        let accText: String = n.accuracy.map { pct($0) } ?? "–"
        let speedText: String = n.avgAnswerMs.map { seconds($0) } ?? "–"
        let perDay: String = n.activeDays > 0 ? tr("Ø %a pro Lerntag", duration(n.ms / n.activeDays)) : tr("nicht gelernt")
        // In Sekunden verglichen: „+1 Min.“ neben „45 Sek.“ wäre falsch
        let time: StatsDelta? = StatsDelta.amount(n.ms / 1000, b.map { $0.ms / 1000 }) { duration($0 * 1000) }
        let right: String = tr("\(fmt(Double(n.correct))) richtig")
        let onPath: String = tr("\(fmt(Double(n.path))) im Lernpfad")
        let days: String = tr("\(n.activeDays) von \(n.days)")
        let since: String = tr("seit %a", shortDay(sum.from, today))
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                StatsTile(label: tr("Lernzeit"), icon: "clock.fill", tint: K.pri, value: duration(n.ms),
                          delta: time, sub: perDay)
                StatsTile(label: tr("Aufgaben"), icon: "checklist", tint: K.pri, value: num(n.answers),
                          delta: StatsDelta.amount(n.answers, b?.answers) { num($0) }, sub: right)
                StatsTile(label: tr("Trefferquote"), icon: "target", tint: K.pri, value: accText,
                          delta: StatsDelta.accuracy(n.accuracy, b?.accuracy), sub: tr("aller Antworten"))
                StatsTile(label: tr("Ø Antwortzeit"), icon: "stopwatch.fill", tint: K.pri, value: speedText,
                          delta: StatsDelta.speed(n.avgAnswerMs, b?.avgAnswerMs), sub: tr("pro Aufgabe"))
                StatsTile(label: tr("Lektionen"), icon: "book.closed.fill", tint: K.pri, value: num(n.lessons),
                          delta: StatsDelta.amount(n.lessons, b?.lessons) { num($0) }, sub: onPath)
                StatsTile(label: tr("Lerntage"), icon: "calendar", tint: K.pri, value: days,
                          delta: StatsDelta.amount(n.activeDays, b?.activeDays) { num($0) }, sub: since)
            }
            // Immer genau eine Zeile, damit beim Umschalten nichts darunter springt
            Text(hint)
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.opacity)
        }
    }

    private var hint: String {
        if range == .all { return tr("Alles seit deinem Start am %a.", Day.long(sum.from)) }
        if sum.before == nil { return tr("Vergleich mit davor: sobald du länger dabei bist.") }
        let days = range == .month ? 30 : 7
        return tr("Pfeile: Vergleich mit den \(days) Tagen davor.")
    }
}

struct StatsTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    let icon: String
    let tint: Color
    let value: String
    let delta: StatsDelta?
    let sub: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(tint)
                Text(label).font(rounded(13, .semibold)).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(value)
                .font(rounded(24, .heavy))
                .foregroundColor(K.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(numberChange(reduceMotion))
            Group {
                if let delta {
                    StatsDeltaChip(delta: delta)
                } else {
                    Text(sub).font(.system(size: 13)).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(height: 18)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value), \(delta?.spoken ?? sub)")
    }
}

// MARK: Lernzeit (Balken)

private struct StatsTimeChart: View, Equatable {
    let range: StatsRange
    let points: [StatPoint]
    let today: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sel = StatsSelection()
    /// Balken wachsen beim ersten Erscheinen
    @State private var grown = false

    nonisolated static func == (a: StatsTimeChart, b: StatsTimeChart) -> Bool {
        a.range == b.range && a.points == b.points && a.today == b.today
    }

    var body: some View {
        let chosen: String? = sel.active(in: range)
        let picked: StatPoint? = points.first { $0.id == chosen }
        let total: Int = points.reduce(0) { $0 + $1.stats.ms }
        let rows: [StatsTable.Row] = points.reversed().map { StatsTable.Row(id: $0.id, label: $0.detail, value: duration($0.stats.ms)) }
        CardBox(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                StatsChartHeader(title: tr("Lernzeit"), value: duration(picked?.stats.ms ?? total),
                                 caption: picked?.detail ?? (range == .all ? tr("seit Beginn") : tr("zusammen")))
                // Neuer Zeitraum: Das ganze Diagramm blendet über, statt Achsen und Balken ineinander zu schieben
                ZStack {
                    chart(picked?.id)
                        .id(range)
                        .transition(.opacity)
                }
                .frame(height: 170)
                StatsTable(rows: rows)
            }
        }
        .onAppear { grown = true }
    }

    private func chart(_ picked: String?) -> some View {
        let up: Bool = grown || reduceMotion
        let most: Double = points.map { Double($0.stats.ms) / 60000 }.max() ?? 0
        let top: Double = niceTop(max(1, most), [5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 360, 480, 600])
        let ids: [String] = axisIDs(points)
        let ratio: Double = range == .month ? 0.7 : 0.6
        let corner: CGFloat = range == .month ? 2 : 4
        let period: String = tr("Zeitraum")
        let minutes: String = tr("Minuten")
        return Chart {
            ForEach(points) { p in
                BarMark(x: .value(period, p.id), y: .value(minutes, up ? Double(p.stats.ms) / 60000 : 0),
                        width: .ratio(ratio))
                    .foregroundStyle(color(p, picked))
                    .cornerRadius(corner)
                    .accessibilityLabel(p.detail)
                    .accessibilityValue(duration(p.stats.ms))
            }
        }
        .chartYScale(domain: 0 ... top)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0, top / 2, top]) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(K.line)
                AxisValueLabel {
                    if let m = v.as(Double.self) { Text(axisTime(m, top)).font(.system(size: 11)).foregroundColor(K.ink3) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: ids) { v in
                AxisValueLabel {
                    if let d = v.as(String.self) { StatsAxisLabel(text: label(d), strong: isCurrent(d)) }
                }
            }
        }
        .chartOverlay { proxy in StatsTapLayer(proxy: proxy) { select($0) } }
        .animation(Motion.grow.delay(0.15), value: grown)
    }

    /// Gewählter Balken kräftig, die anderen blass; ohne Auswahl ist der laufende Abschnitt kräftig.
    private func color(_ p: StatPoint, _ picked: String?) -> Color {
        if let picked { return p.id == picked ? K.pri : K.pri.opacity(0.3) }
        return p.current ? K.pri : K.pri.opacity(0.45)
    }

    private func isCurrent(_ id: String) -> Bool { points.first { $0.id == id }?.current ?? false }

    private func label(_ id: String) -> String {
        guard let p = points.first(where: { $0.id == id }) else { return "" }
        if range == .week && p.current { return tr("Heute") }
        return p.label
    }

    private func select(_ id: String) {
        Haptics.selection()
        var s = sel
        let tick = s.toggle(id, in: range)
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { sel = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard sel.tick == tick else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { sel.id = nil }
        }
    }
}

/// Beschriftung der Zeitachse (heute bzw. laufende Woche hervorgehoben)
private struct StatsAxisLabel: View {
    let text: String
    let strong: Bool

    var body: some View {
        Text(text)
            .font(rounded(11, strong ? .heavy : .semibold))
            .foregroundColor(strong ? K.pri : K.ink3)
            .fixedSize()
    }
}

// MARK: Trefferquote und Antwortzeit (Linien)

private struct StatsTrendChart: View, Equatable {
    enum Kind { case accuracy, speed }

    let kind: Kind
    let range: StatsRange
    let points: [StatPoint]
    /// Summe des Zeitraums (für den großen Wert oben)
    let total: PeriodStats
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sel = StatsSelection()

    nonisolated static func == (a: StatsTrendChart, b: StatsTrendChart) -> Bool {
        a.kind == b.kind && a.range == b.range && a.points == b.points && a.total == b.total
    }

    /// Ein Punkt der Linie (nur Abschnitte mit genug Antworten)
    private struct Dot: Identifiable {
        let id: String
        let v: Double
        let detail: String
        let text: String
    }

    var body: some View {
        let dots: [Dot] = makeDots()
        let chosen: String? = sel.active(in: range)
        let picked: Dot? = dots.first { $0.id == chosen }
        let accuracy: Bool = kind == .accuracy
        let overall: String = accuracy ? (total.accuracy.map { pct($0) } ?? "–") : (total.avgAnswerMs.map { seconds($0) } ?? "–")
        let caption: String = accuracy ? tr("im Schnitt") : tr("im Schnitt, weniger ist besser")
        let rows: [StatsTable.Row] = dots.reversed().map { StatsTable.Row(id: $0.id, label: $0.detail, value: $0.text) }
        CardBox(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                StatsChartHeader(title: accuracy ? tr("Trefferquote") : tr("Ø Antwortzeit"), value: picked?.text ?? overall,
                                 caption: picked?.detail ?? caption)
                // Diagramm und Hinweis sind gleich hoch: Beim Umschalten blendet nur der Inhalt über
                ZStack(alignment: .leading) {
                    if dots.count < 2 {
                        Text(tooLittle)
                            .font(.system(size: 14))
                            .foregroundColor(K.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity)
                    } else {
                        chart(dots, picked)
                            .id(range)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 150)
                if !rows.isEmpty { StatsTable(rows: rows) }
            }
        }
    }

    private var tooLittle: String {
        // Wie in `makeDots`: Eine kurze Fehler-Runde allein ergibt noch keinen Punkt
        if range != .all { return tr("Noch zu wenig Daten. Löse an mindestens zwei Tagen je 5 Aufgaben, dann siehst du hier deinen Verlauf.") }
        // „Gesamt“ zeigt Wochen und ab einem halben Jahr Monate (deren Kennung ist immer ein Monatserster)
        let monthly: Bool = points.count > 1 && points.allSatisfy { $0.id.hasSuffix("-01") }
        return monthly
            ? tr("Noch zu wenig Daten. Löse in mindestens zwei Monaten je 5 Aufgaben, dann siehst du hier deinen Verlauf.")
            : tr("Noch zu wenig Daten. Löse in mindestens zwei Wochen je 5 Aufgaben, dann siehst du hier deinen Verlauf.")
    }

    private func chart(_ dots: [Dot], _ picked: Dot?) -> some View {
        let ids: [String] = points.map(\.id)
        let labels: [String] = axisIDs(points)
        let lo: Double = lower(dots)
        let hi: Double = upper(dots)
        let accuracy: Bool = kind == .accuracy
        let name: String = accuracy ? tr("Trefferquote") : tr("Antwortzeit")
        let period: String = tr("Zeitraum")
        let base: String = tr("Basis")
        let showPoints: Bool = dots.count <= 14
        let fill = LinearGradient(colors: [K.pri.opacity(0.22), K.pri.opacity(0.02)], startPoint: .top, endPoint: .bottom)
        return Chart {
            ForEach(dots) { d in
                AreaMark(x: .value(period, d.id), yStart: .value(base, lo), yEnd: .value(name, d.v))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(fill)
                LineMark(x: .value(period, d.id), y: .value(name, d.v))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(K.pri)
                    .accessibilityLabel(d.detail)
                    .accessibilityValue(d.text)
                if showPoints || d.id == picked?.id {
                    PointMark(x: .value(period, d.id), y: .value(name, d.v))
                        .symbolSize(d.id == picked?.id ? 120 : 56)
                        .foregroundStyle(K.pri)
                }
            }
            if let picked {
                RuleMark(x: .value(period, picked.id))
                    .foregroundStyle(K.ink3.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartXScale(domain: ids)
        .chartYScale(domain: lo ... hi)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [lo, (lo + hi) / 2, hi]) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(K.line)
                AxisValueLabel {
                    if let x = v.as(Double.self) {
                        Text(accuracy ? tr("\(fmt(x))\(NB)%") : tr("\(fmt(x))\(NB)s")).font(.system(size: 11)).foregroundColor(K.ink3)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: labels) { v in
                AxisValueLabel {
                    if let d = v.as(String.self) { StatsAxisLabel(text: label(d), strong: isCurrent(d)) }
                }
            }
        }
        .chartOverlay { proxy in StatsTapLayer(proxy: proxy) { select($0, dots) } }
    }

    private func makeDots() -> [Dot] {
        points.compactMap { p -> Dot? in
            if kind == .accuracy {
                guard p.stats.answers >= 5, let a = p.stats.accuracy else { return nil }
                return Dot(id: p.id, v: a * 100, detail: p.detail, text: pct(a))
            }
            guard p.stats.rn >= 5, let ms = p.stats.avgAnswerMs else { return nil }
            return Dot(id: p.id, v: ms / 1000, detail: p.detail, text: seconds(ms))
        }
    }

    /// Untere Grenze: Trefferquote knapp unter dem kleinsten Wert (in Zehnern), Zeit immer ab 0
    private func lower(_ dots: [Dot]) -> Double {
        guard kind == .accuracy, let m = dots.map(\.v).min() else { return 0 }
        return max(0, min(80, ((m - 5) / 10).rounded(.down) * 10))
    }

    private func upper(_ dots: [Dot]) -> Double {
        if kind == .accuracy { return 100 }
        return niceTop((dots.map(\.v).max() ?? 0) * 1.1, [4, 6, 8, 10, 12, 15, 20, 30, 45, 60])
    }

    private func isCurrent(_ id: String) -> Bool { points.first { $0.id == id }?.current ?? false }

    private func label(_ id: String) -> String {
        guard let p = points.first(where: { $0.id == id }) else { return "" }
        if range == .week && p.current { return tr("Heute") }
        return p.label
    }

    private func select(_ id: String, _ dots: [Dot]) {
        // Nur Abschnitte mit Wert sind wählbar; ein Tipp daneben hebt die Auswahl auf
        let has = dots.contains(where: { $0.id == id })
        let old: String? = sel.active(in: range)
        guard has || old != nil else { return }
        Haptics.selection()
        var s = sel
        let tick = s.toggle(has ? id : (old ?? id), in: range)
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { sel = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard sel.tick == tick else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { sel.id = nil }
        }
    }
}

// MARK: Fortschritt

private struct StatsProgress: View {
    let path: PathStats
    let forecast: Forecast?
    let goal: Int

    var body: some View {
        let units: String = tr("\(path.unitsDone) von \(path.unitsTotal) Einheiten")
        let mastered: String = tr("\(path.mastered) von \(path.skillsTotal) Themen gemeistert")
        let levels: String = path.levels.indices.map { "\(StatsLevelBar.name($0)) \(path.levels[$0])" }.joined(separator: ", ")
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    StatsRing(value: path.fraction)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr("Lernpfad")).font(rounded(17)).foregroundColor(K.ink)
                        Text(tr("\(path.lessonsDone) von \(path.lessonsTotal) Lektionen"))
                            .font(.system(size: 15))
                            .foregroundColor(K.ink2)
                        Text("\(units) · \(mastered)")
                            .font(.system(size: 13))
                            .foregroundColor(K.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Themen nach Stufe")).font(rounded(14, .semibold)).foregroundColor(K.ink2)
                    StatsLevelBar(levels: path.levels)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], alignment: .leading, spacing: 6) {
                        ForEach(path.levels.indices, id: \.self) { i in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(StatsLevelBar.color(i))
                                    .frame(width: 12, height: 12)
                                Text("\(StatsLevelBar.name(i)): \(path.levels[i])")
                                    .font(.system(size: 13))
                                    .foregroundColor(K.ink2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr("Themen nach Stufe") + ": " + levels)

                Divider()

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: forecast == nil ? "trophy.fill" : "flag.checkered")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(forecast == nil ? K.gold : K.pri)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 4) {
                        if let f = forecast {
                            Text(tr("Noch \(plural(f.remaining, "Lektion", "Lektionen"))")).font(rounded(17)).foregroundColor(K.ink)
                            Text(text(f)).font(.system(size: 15)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(tr("Lernpfad geschafft!")).font(rounded(17)).foregroundColor(K.ink)
                            Text(tr("Du hast alle Einheiten abgeschlossen. Im Training bleibt dein Kopfkapital frisch."))
                                .font(.system(size: 15))
                                .foregroundColor(K.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func text(_ f: Forecast) -> String {
        let when = tr("%a (etwa am %b)", inTime(f.calendarDays), Day.long(f.finish))
        if f.measured {
            let n = one(f.perDay)
            let d = one(f.daysPerWeek)
            let lessons: String = n == "1" ? tr("1 Lektion") : tr("\(n) Lektionen")
            let days: String = d == "1" ? tr("an 1 Tag") : tr("an \(d) Tagen")
            return tr("Bei deinem Tempo – Ø %a %b pro Woche – bist du %c durch.", lessons, days, when)
        }
        return tr("Mit deinem Tagesziel von \(goal) XP (etwa \(plural(Int(f.perDay), "Lektion", "Lektionen")) am Tag) bist du %a durch.", when)
    }
}

/// Ring mit dem Anteil des Lernpfads; füllt sich beim Erscheinen
private struct StatsRing: View {
    let value: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        let v = min(1, max(0, value))
        let to: CGFloat = shown || reduceMotion ? CGFloat(v) : 0
        ZStack {
            Circle().stroke(K.bg3, lineWidth: 10)
            Circle()
                .trim(from: 0, to: to)
                .stroke(K.pri, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(pct(v)).font(rounded(19, .heavy)).foregroundColor(K.ink)
        }
        .frame(width: 84, height: 84)
        .animation(Motion.grow.delay(0.15), value: shown)
        .onAppear { shown = true }
        .accessibilityHidden(true)
    }
}

/// Gestapelter Balken: Themen je Stufe (eine Farbe, heller = niedrigere Stufe)
private struct StatsLevelBar: View {
    let levels: [Int]

    static func color(_ i: Int) -> Color {
        switch i {
        case 0: return K.bg3
        case 1: return K.pri.opacity(0.35)
        case 2: return K.pri.opacity(0.65)
        default: return K.pri
        }
    }

    static func name(_ i: Int) -> String {
        switch i {
        case 0: return tr("Noch offen")
        case 1: return tr("Stufe 1")
        case 2: return tr("Stufe 2")
        default: return tr("Gemeistert")
        }
    }

    var body: some View {
        GeometryReader { g in
            let w: [CGFloat] = widths(g.size.width)
            HStack(spacing: 2) {
                ForEach(levels.indices, id: \.self) { i in
                    if levels[i] > 0 {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(StatsLevelBar.color(i))
                            .frame(width: w[i])
                    }
                }
            }
        }
        .frame(height: 14)
    }

    private func widths(_ total: CGFloat) -> [CGFloat] {
        let shown = levels.filter { $0 > 0 }.count
        let gaps = CGFloat(max(0, shown - 1)) * 2
        let sum = CGFloat(max(1, levels.reduce(0, +)))
        let room = max(0, total - gaps)
        return levels.map { n -> CGFloat in n > 0 ? max(3, room * CGFloat(n) / sum) : 0 }
    }
}

// MARK: Verbesserung

private struct StatsImprovement: View {
    let overall: Improvement?
    let trends: [SkillTrend]
    let today: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAll = false

    var body: some View {
        CardBox(padding: 16) {
            if overall == nil && trends.isEmpty {
                StatsNote(icon: "chart.line.uptrend.xyaxis",
                          text: tr("Sobald du mehr gerechnet hast, siehst du hier, wie du dich verbesserst: Anfang gegen jetzt, insgesamt und pro Thema."))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if let o = overall {
                        let early: String = shortSpan(o.earlyFrom, o.earlyTo, today)
                        let recent: String = shortSpan(o.recentFrom, o.recentTo, today)
                        Text(tr("Anfang gegen jetzt")).font(rounded(17)).foregroundColor(K.ink)
                        HStack(alignment: .top, spacing: 12) {
                            StatsCompare(title: tr("Trefferquote"), before: o.early.accuracy.map { pct($0) },
                                         now: o.recent.accuracy.map { pct($0) },
                                         delta: StatsDelta.accuracy(o.recent.accuracy, o.early.accuracy))
                            StatsCompare(title: tr("Ø Antwortzeit"), before: o.early.avgAnswerMs.map { seconds($0) },
                                         now: o.recent.avgAnswerMs.map { seconds($0) },
                                         delta: StatsDelta.speed(o.recent.avgAnswerMs, o.early.avgAnswerMs))
                        }
                        Text(tr("Anfang: %a · jetzt: %b", early, recent))
                            .font(.system(size: 12))
                            .foregroundColor(K.ink3)
                    }
                    if !trends.isEmpty {
                        if overall != nil { Divider() }
                        Text(tr("Pro Thema: die ersten gegen die letzten \(SkillProgress.historyCount) Antworten"))
                            .font(.system(size: 13))
                            .foregroundColor(K.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(showAll ? trends : Array(trends.prefix(4))) { t in
                            StatsTrendRow(t: t)
                        }
                        if trends.count > 4 {
                            Button(showAll ? tr("Weniger anzeigen") : tr("Alle \(trends.count) Themen anzeigen")) {
                                withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { showAll.toggle() }
                            }
                            .font(rounded(15, .semibold))
                            .foregroundColor(K.pri)
                        }
                    }
                }
            }
        }
    }
}

/// Vorher → nachher mit Veränderung
private struct StatsCompare: View {
    let title: String
    let before: String?
    let now: String?
    let delta: StatsDelta?

    var body: some View {
        let change: String = tr("%a: anfangs %b, jetzt %c", title, before ?? tr("unbekannt"), now ?? tr("unbekannt"))
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(rounded(13, .semibold)).foregroundColor(K.ink3)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(before ?? "–").font(rounded(17, .semibold)).foregroundColor(K.ink3)
                Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold)).foregroundColor(K.ink3)
                Text(now ?? "–").font(rounded(22, .heavy)).foregroundColor(K.ink)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            if let delta { StatsDeltaChip(delta: delta) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(change + (delta.map { ", \($0.spoken)" } ?? ""))
    }
}

struct StatsTrendRow: View {
    let t: SkillTrend

    /// Gesamteindruck aus Trefferquote und Tempo
    private var verdict: StatsDelta {
        if t.score > 2 { return StatsDelta(text: tr("besser"), spoken: tr("besser geworden"), dir: 1, good: true) }
        if t.score < -2 { return StatsDelta(text: tr("schwächer"), spoken: tr("schwächer geworden"), dir: -1, good: false) }
        return StatsDelta(text: tr("stabil"), spoken: tr("gleich geblieben"), dir: 0, good: nil)
    }

    var body: some View {
        let v = verdict
        let title: String = tr(t.title)
        let detail = "\(pct(t.early.acc)) → \(pct(t.recent.acc)) · \(seconds(t.early.ms)) → \(seconds(t.recent.ms))"
        let acc: String = tr("%a: anfangs %b, jetzt %c", tr("Trefferquote"), pct(t.early.acc), pct(t.recent.acc))
        let speed: String = tr("%a: anfangs %b, jetzt %c", tr("Ø Antwortzeit"), seconds(t.early.ms), seconds(t.recent.ms))
        HStack(spacing: 10) {
            Circle().fill(K.unitInk(t.unit)).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(rounded(15, .semibold)).foregroundColor(K.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(.system(size: 13).monospacedDigit()).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 6)
            StatsDeltaChip(delta: v)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(acc); \(speed); \(v.spoken)")
    }
}

/// Hinweis, solange es noch zu wenig Daten gibt
private struct StatsNote: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundColor(K.pri).frame(width: 26)
            Text(text).font(.system(size: 15)).foregroundColor(K.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: Stärken und Schwächen

private struct StatsSkills: View {
    let strong: [SkillStat]
    let weak: [SkillStat]
    let practice: (String) -> Void

    var body: some View {
        CardBox(padding: 16) {
            if strong.isEmpty && weak.isEmpty {
                StatsNote(icon: "scope", text: tr("Beantworte in einem Thema mindestens 8 Aufgaben – dann zeige ich dir hier deine Stärken und Schwächen."))
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if !strong.isEmpty {
                        Label(tr("Deine Stärken"), systemImage: "star.fill")
                            .font(rounded(16))
                            .foregroundColor(K.goldInk)
                        ForEach(strong) { s in StatsSkillRow(s: s, action: nil) }
                    }
                    if !strong.isEmpty && !weak.isEmpty { Divider().padding(.vertical, 2) }
                    if !weak.isEmpty {
                        Label(tr("Hier lohnt sich Übung"), systemImage: "arrow.triangle.2.circlepath")
                            .font(rounded(16))
                            .foregroundColor(K.badInk)
                        ForEach(weak) { s in
                            StatsSkillRow(s: s) { practice(s.id) }
                        }
                    }
                }
            }
        }
    }
}

struct StatsSkillRow: View {
    let s: SkillStat
    let action: (() -> Void)?

    var body: some View {
        // Beruht die Quote nur auf den letzten Antworten, steht „zuletzt“ davor (sonst passt sie nicht zur Anzahl)
        let acc: String = s.basis < s.answers ? tr("zuletzt %a richtig", pct(s.acc)) : tr("%a richtig", pct(s.acc))
        let first: String = acc + " · " + counted(s.answers, "Aufgabe", "Aufgaben")
        let all: String = first + (s.avgMs.map { " · " + tr("Ø %a", seconds($0)) } ?? "")
        let speed: String? = s.avgMs.map { tr("Ø %a pro Aufgabe", seconds($0)) }
        let title: String = tr(s.title)
        HStack(spacing: 10) {
            Circle().fill(K.unitInk(s.unit)).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(rounded(15, .semibold)).foregroundColor(K.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                // Passt alles in eine Zeile, steht es in einer; sonst kommt das Tempo sauber in eine zweite Zeile
                ViewThatFits(in: .horizontal) {
                    Text(all).lineLimit(1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(first).lineLimit(1).minimumScaleFactor(0.7)
                        if let speed { Text(speed).lineLimit(1).minimumScaleFactor(0.7) }
                    }
                }
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 6)
            if let action {
                Button(tr("Üben"), action: action)
                    .font(rounded(15, .semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(K.pri)
                    .accessibilityLabel(tr("%a üben", title))
            }
        }
    }
}

// MARK: Einheiten

private struct StatsUnits: View {
    let units: [UnitStat]

    var body: some View {
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(units) { u in
                    let acc: String = u.acc.map { pct($0) } ?? "–"
                    let detail: String = counted(u.answers, "Aufgabe", "Aufgaben") + (u.avgMs.map { " · " + tr("Ø %a", seconds($0)) } ?? "")
                    let title: String = tr(u.title)
                    let name: String = tr("Einheit \(u.id + 1): %a", title)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(u.id + 1). \(title)").font(rounded(15, .semibold)).foregroundColor(K.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            Text(acc).font(rounded(15, .heavy).monospacedDigit()).foregroundColor(K.ink)
                        }
                        Meter(value: u.acc ?? 0, color: K.unitInk(u.id), height: 8, animation: Motion.grow)
                        Text(detail).font(.system(size: 12)).foregroundColor(K.ink3)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(name), \(tr("%a richtig", acc)), \(detail)")
                }
            }
        }
    }
}

// MARK: Lernkalender

private struct StatsCalendar: View, Equatable {
    let weeks: [[CalendarDay]]
    let today: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picked: String?
    @State private var tick = 0

    nonisolated static func == (a: StatsCalendar, b: StatsCalendar) -> Bool { a.weeks == b.weeks && a.today == b.today }

    var body: some View {
        let past: [CalendarDay] = weeks.flatMap { $0 }.filter { !$0.future }
        let learned = past.filter { $0.xp > 0 }.count
        let goalDays = past.filter { $0.level >= 3 }.count
        let sel: CalendarDay? = past.first { $0.id == picked }
        let title: String = sel.map { "\(Day.name($0.id)), \(shortDay($0.id, today))" } ?? tr("Letzte \(weeks.count) Wochen")
        let info: String = sel.map { $0.xp > 0 ? "\(num($0.xp)) XP" : tr("nicht gelernt") } ?? counted(learned, "Lerntag", "Lerntage")
        CardBox(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(rounded(15, .semibold)).foregroundColor(K.ink).contentTransition(.opacity)
                    Spacer()
                    Text(info).font(.system(size: 13)).foregroundColor(K.ink3).contentTransition(.opacity)
                }
                HStack(spacing: 3) {
                    Color.clear.frame(maxWidth: .infinity, minHeight: 12, maxHeight: 12)
                    ForEach(weeks.indices, id: \.self) { w in
                        Color.clear
                            .frame(maxWidth: .infinity, minHeight: 12, maxHeight: 12)
                            .overlay(alignment: .leading) {
                                Text(monthLabel(w)).font(.system(size: 10, weight: .semibold)).foregroundColor(K.ink3).fixedSize()
                            }
                    }
                }
                HStack(alignment: .top, spacing: 3) {
                    VStack(spacing: 3) {
                        ForEach(0 ..< 7, id: \.self) { r in
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    Text(r % 2 == 0 ? Day.initials(Day.add("2026-01-05", r)) : "")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(K.ink3)
                                        .fixedSize()
                                }
                        }
                    }
                    ForEach(weeks.indices, id: \.self) { w in
                        VStack(spacing: 3) {
                            ForEach(weeks[w]) { d in
                                StatsCalendarCell(day: d, today: d.id == today, selected: d.id == picked)
                            }
                        }
                    }
                }
                .overlay {
                    // Eine Fläche für alle Felder: trifft auch zwischen den kleinen Kästchen
                    GeometryReader { g in
                        Rectangle().fill(Color.clear).contentShape(Rectangle())
                            .gesture(SpatialTapGesture().onEnded { v in
                                if let d = day(at: v.location, width: g.size.width) { pick(d) }
                            })
                    }
                }
                HStack(spacing: 4) {
                    Text(tr("weniger")).font(.system(size: 11)).foregroundColor(K.ink3)
                    ForEach(0 ..< 5, id: \.self) { l in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(StatsCalendarCell.color(l))
                            .frame(width: 12, height: 12)
                    }
                    Text(tr("mehr")).font(.system(size: 11)).foregroundColor(K.ink3)
                    Spacer(minLength: 8)
                    Text(tr("Tagesziel an \(plural(goalDays, "Tag", "Tagen"))")).font(.system(size: 11)).foregroundColor(K.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Lernkalender: in den letzten \(weeks.count) Wochen an \(plural(learned, "Tag", "Tagen")) gelernt, an \(plural(goalDays, "Tag", "Tagen")) davon das Tagesziel geschafft."))
    }

    /// Monatsname über der ersten Woche eines Monats (nicht zu dicht am nächsten)
    private func monthLabel(_ w: Int) -> String {
        guard weeks.indices.contains(w), let first = weeks[w].first else { return "" }
        let m = month(first.id)
        if w == 0 {
            let later = weeks[min(weeks.count - 1, 2)].first.map { month($0.id) } ?? m
            return later == m ? Day.monthName(m) : ""
        }
        guard let prev = weeks[w - 1].first, month(prev.id) != m else { return "" }
        return Day.monthName(m)
    }

    private func month(_ id: String) -> Int { max(1, min(12, Int(id.dropFirst(5).prefix(2)) ?? 1)) }

    /// Feld unter dem Finger. 17 gleich breite Spalten mit 3 Punkt Abstand, die erste trägt die Wochentage.
    private func day(at p: CGPoint, width: CGFloat) -> CalendarDay? {
        let pitch: CGFloat = (width + 3) / CGFloat(weeks.count + 1)
        guard pitch > 0, p.x >= pitch, p.y >= 0 else { return nil }
        let w = Int(p.x / pitch) - 1
        let r = Int(p.y / pitch)
        guard weeks.indices.contains(w), weeks[w].indices.contains(r) else { return nil }
        return weeks[w][r]
    }

    /// Wie in den Diagrammen: nochmal antippen oder nach 4 s wieder aus
    private func pick(_ d: CalendarDay) {
        guard !d.future else { return }
        Haptics.selection()
        tick += 1
        let t = tick
        withAnimation(Motion.pick(Motion.snappy, reduceMotion)) { picked = picked == d.id ? nil : d.id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard tick == t else { return }
            withAnimation(Motion.pick(Motion.smooth, reduceMotion)) { picked = nil }
        }
    }
}

private struct StatsCalendarCell: View {
    let day: CalendarDay
    let today: Bool
    let selected: Bool

    static func color(_ level: Int) -> Color {
        switch level {
        case 1: return K.pri.opacity(0.28)
        case 2: return K.pri.opacity(0.52)
        case 3: return K.pri.opacity(0.78)
        case 4: return K.pri
        default: return K.bg3
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        let ring: Color = selected || today ? K.ink : Color.clear
        let width: CGFloat = selected ? 2 : 1.5
        shape
            .fill(day.future ? Color.clear : StatsCalendarCell.color(day.level))
            .aspectRatio(1, contentMode: .fit)
            .overlay(shape.strokeBorder(ring, lineWidth: width))
    }
}

// MARK: Tageszeiten

private struct StatsDayParts: View {
    let parts: [DayPart]

    var body: some View {
        let top = parts.map(\.lessons).max() ?? 0
        let fav: DayPart? = top > 0 ? parts.first(where: { $0.lessons == top }) : nil
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                if let fav {
                    Text(tr("Du lernst am liebsten %a.", fav.title.lowercased())).font(rounded(17)).foregroundColor(K.ink)
                }
                ForEach(parts) { p in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.title).font(rounded(14, .semibold)).foregroundColor(K.ink)
                            Text(p.hours).font(.system(size: 11)).foregroundColor(K.ink3)
                        }
                        .frame(width: 96, alignment: .leading)
                        Meter(value: top > 0 ? Double(p.lessons) / Double(top) : 0, color: p.id == fav?.id ? K.pri : K.pri.opacity(0.45), height: 8,
                              animation: Motion.grow)
                        Text(num(p.lessons)).font(rounded(14, .heavy).monospacedDigit()).foregroundColor(K.ink)
                            .lineLimit(1).minimumScaleFactor(0.6).frame(width: 34, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(p.title), \(p.hours): \(counted(p.lessons, "Lektion", "Lektionen"))")
                }
            }
        }
    }
}

// MARK: Rekorde

private struct StatsRecords: View {
    let r: Records
    let today: String

    var body: some View {
        let total: String = tr("Insgesamt %a Lernzeit und \(plural(r.totalAnswers, "Aufgabe", "Aufgaben")) an \(plural(r.activeDays, "Lerntag", "Lerntagen")).", duration(r.totalMs))
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                StatsRecordTile(icon: "flame.fill", tint: K.flame, label: tr("Längste Serie"), value: counted(r.bestStreak, "Tag", "Tage"), day: nil, today: today)
                StatsRecordTile(icon: "star.fill", tint: K.gold, label: tr("Bester Tag"), value: r.bestXP.map { "\(num($0.value)) XP" } ?? "–", day: r.bestXP?.day, today: today)
                StatsRecordTile(icon: "checklist", tint: K.pri, label: tr("Meiste Aufgaben"), value: r.mostAnswers.map { num($0.value) } ?? "–", day: r.mostAnswers?.day, today: today)
                StatsRecordTile(icon: "clock.fill", tint: K.pri, label: tr("Längste Lernzeit"), value: r.longestTime.map { duration($0.value) } ?? "–", day: r.longestTime?.day, today: today)
                StatsRecordTile(icon: "hare.fill", tint: K.pri, label: tr("Schnellster Tag"), value: r.fastestDay.map { tr("Ø %a", seconds(Double($0.value))) } ?? "–", day: r.fastestDay?.day, today: today)
                StatsRecordTile(icon: "checkmark.seal.fill", tint: K.pri, label: tr("Richtig in Folge"), value: r.comboBest > 0 ? num(r.comboBest) : "–", day: nil, today: today)
                StatsRecordTile(icon: "bolt.fill", tint: K.gold, label: tr("Blitz-Rekord"), value: r.blitzBest > 0 ? counted(r.blitzBest, "Punkt", "Punkte") : "–", day: nil, today: today)
                StatsRecordTile(icon: "sparkles", tint: K.gold, label: tr("Fehlerfrei"), value: counted(r.perfect, "Lektion", "Lektionen"), day: nil, today: today)
                StatsRecordTile(icon: "graduationcap.fill", tint: K.pri, label: tr("Probeprüfung"), value: r.examBest > 0 ? counted(r.examBest, "Punkt", "Punkte") : "–", day: nil, today: today,
                                sub: r.examBest > 0 ? tr("Note \(ExamGrade(points: r.examBest).n)") : " ")
                StatsRecordTile(icon: "checkmark.circle.fill", tint: K.ok, label: tr("Tagesaufgaben"), value: counted(r.questDays, "Tag", "Tage"), day: nil, today: today,
                                sub: tr("alle drei geschafft"))
            }
            Text(total)
                .font(.system(size: 13))
                .foregroundColor(K.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct StatsRecordTile: View {
    let icon: String
    let tint: Color
    let label: String
    let value: String
    let day: String?
    let today: String
    /// Zeile unter dem Wert, wenn es kein Datum gibt
    var sub = " "

    var body: some View {
        let when: String = day.map { tr("am %a", shortDay($0, today)) } ?? sub
        let spokenWhen: String = day.map { ", " + tr("am %a", Day.long($0)) } ?? (sub == " " ? "" : ", \(sub)")
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(tint)
                Text(label).font(rounded(13, .semibold)).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(value).font(rounded(20, .heavy)).foregroundColor(K.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(when).font(.system(size: 12)).foregroundColor(K.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.bg2))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)\(spokenWhen)")
    }
}
