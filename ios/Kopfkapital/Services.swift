import AVFoundation
import KopfkapitalCore
import UIKit
import UserNotifications

// Töne (selbst erzeugt, keine Audiodateien), Vibration und die tägliche Erinnerung.

enum Sfx: String, CaseIterable {
    case ok, bad, combo, done, goal, tap
}

/// Kurze Klänge der App. Alle Klänge werden einmal im Hintergrund erzeugt und als vorbereitete Player behalten –
/// je Klang ein kleiner Pool, damit schnell wiederholte Töne (z. B. beim Tippen) nicht abgeschnitten werden.
/// Die Audiositzung ist „ambient“: Musik anderer Apps läuft weiter, und der Lautlos-Schalter wird respektiert.
/// Nach Anrufen, Siri oder einem Neustart der Audiodienste wird die Sitzung von selbst wieder hergestellt.
final class SoundPlayer {
    static let shared = SoundPlayer()

    /// Töne an/aus (Einstellung). Beim Einschalten werden die Klänge im Hintergrund vorbereitet.
    var enabled = true {
        didSet { if enabled { prepare() } }
    }

    private var pools: [Sfx: [AVAudioPlayer]] = [:]
    private var nextSlot: [Sfx: Int] = [:]
    private var prepared = false          // Vorbereitung gestartet
    private var generation = 0            // steigt, wenn die Audiodienste neu gestartet wurden
    private var sessionReady = false
    private let rearm = SfxRearm()
    private let queue = DispatchQueue(label: "kopfkapital.sfx", qos: .userInitiated)
    private var observers: [NSObjectProtocol] = []

    init() {
        let nc = NotificationCenter.default
        // Nach einer Unterbrechung (Anruf, Wecker, Siri) die Sitzung wieder aktivieren, sonst bleiben Töne stumm
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw == AVAudioSession.InterruptionType.ended.rawValue { self?.reactivate() }
        })
        // Audiodienste wurden neu gestartet: alle Player sind ungültig und werden neu angelegt
        observers.append(nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            self?.reset()
        })
        // Das Ende einer Unterbrechung wird nicht immer gemeldet (z. B. wenn die App im Hintergrund war)
        observers.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.reactivate()
        })
    }

    /// Klänge vorbereiten. Geschieht von selbst beim Start (sobald `enabled` gesetzt wird) und beim Einschalten.
    func prepare() {
        guard enabled, !prepared else { return }
        prepared = true
        let gen = generation
        let missing = Sfx.allCases.filter { pools[$0] == nil }
        let rearm = self.rearm
        queue.async {
            SoundPlayer.activateSession()
            let made = Dictionary(uniqueKeysWithValues: missing.map { ($0, SoundPlayer.makePool($0, rearm: rearm)) })
            DispatchQueue.main.async {
                guard self.generation == gen else { return }
                self.sessionReady = true
                for (s, pool) in made where self.pools[s] == nil { self.pools[s] = pool }
            }
        }
    }

    func play(_ s: Sfx) {
        guard enabled else { return }
        if !sessionReady {
            SoundPlayer.activateSession()
            sessionReady = true
        }
        // Läuft die Vorbereitung noch, diesen einen Klang sofort anlegen
        if pools[s] == nil { pools[s] = SoundPlayer.makePool(s, rearm: rearm) }
        guard let pool = pools[s], !pool.isEmpty else { return }
        // Freien Player nehmen; sind alle belegt, reihum den ältesten neu starten
        let first = (nextSlot[s] ?? 0) % pool.count
        var pick = first
        for k in 0 ..< pool.count where !pool[(first + k) % pool.count].isPlaying {
            pick = (first + k) % pool.count
            break
        }
        nextSlot[s] = (pick + 1) % pool.count
        let p = pool[pick]
        p.currentTime = 0
        if !p.play() {
            // z. B. direkt nach einer Unterbrechung: Sitzung aktivieren und einmal neu versuchen
            SoundPlayer.activateSession()
            p.prepareToPlay()
            p.play()
        }
    }

    /// Sitzung im Hintergrund wieder aktivieren (blockiert die Oberfläche nicht)
    private func reactivate() {
        guard enabled else { return }
        queue.async { SoundPlayer.activateSession() }
    }

    private func reset() {
        generation += 1
        pools = [:]
        nextSlot = [:]
        prepared = false
        sessionReady = false
        prepare()
    }

    private static func activateSession() {
        let session = AVAudioSession.sharedInstance()
        // „ambient“: respektiert den Lautlos-Schalter und unterbricht keine Musik
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private static func makePool(_ s: Sfx, rearm: SfxRearm) -> [AVAudioPlayer] {
        let data = wav(for: s)
        let count: Int
        switch s {
        case .tap: count = 4
        case .ok, .bad: count = 2
        default: count = 1
        }
        var pool: [AVAudioPlayer] = []
        for _ in 0 ..< count {
            guard let p = try? AVAudioPlayer(data: data) else { continue }
            p.delegate = rearm
            p.prepareToPlay()
            pool.append(p)
        }
        return pool
    }

    // MARK: Klangerzeugung

    /// Ein Ton: Grundton mit etwas Obertönen (weicher Glocken-/Marimbaklang), sanft ein- und ausgeblendet.
    private struct Tone {
        var f: Double              // Frequenz in Hz
        var start: Double          // Einsatz in s
        var dur: Double            // Länge bis zum Ausklingen in s
        var gain = 0.2             // Spitzenpegel (0…1)
        var glide = 1.0            // Frequenzfaktor am Ende (1 = gleichbleibend)
        var bright = 0.35          // Anteil der Obertöne
        var attack = 0.006         // Einblenden in s
    }

    /// Gleiche Tonfolgen wie die WebAudio-Klänge der Web-Version, aber runder: Sinus mit abklingenden Obertönen
    /// statt Dreieck/Rechteck, das „Falsch“ als freundliches, fallendes „Oh-oh“ statt eines Summers.
    private static func tones(_ s: Sfx) -> [Tone] {
        switch s {
        case .ok:
            return [Tone(f: 660, start: 0, dur: 0.13, gain: 0.2), Tone(f: 990, start: 0.085, dur: 0.26, gain: 0.22)]
        case .bad:
            return [Tone(f: 349, start: 0, dur: 0.16, gain: 0.15, bright: 0.6),
                    Tone(f: 262, start: 0.14, dur: 0.28, gain: 0.15, glide: 0.94, bright: 0.6)]
        case .combo:
            return [Tone(f: 784, start: 0, dur: 0.1, gain: 0.18), Tone(f: 988, start: 0.07, dur: 0.1, gain: 0.18),
                    Tone(f: 1319, start: 0.14, dur: 0.3, gain: 0.2)]
        case .done:
            let notes: [Double] = [523, 659, 784, 1047]
            return notes.indices.map { (i: Int) -> Tone in
                Tone(f: notes[i], start: Double(i) * 0.09, dur: i == 3 ? 0.42 : 0.24, gain: 0.16)
            }
        case .goal:
            let notes: [Double] = [659, 784, 988, 1319]
            return notes.indices.map { (i: Int) -> Tone in
                Tone(f: notes[i], start: Double(i) * 0.11, dur: i == 3 ? 0.55 : 0.32, gain: 0.16)
            }
        case .tap:
            // Kurzes, weiches „Plopp“
            return [Tone(f: 1250, start: 0, dur: 0.028, gain: 0.07, glide: 0.85, bright: 0, attack: 0.002)]
        }
    }

    private static let rate = 44_100.0

    private static func wav(for s: Sfx) -> Data {
        let ts = tones(s)
        let release = 0.03
        let total = (ts.map { $0.start + $0.dur + release }.max() ?? 0.1) + 0.02
        var buf = [Double](repeating: 0, count: Int(total * rate))
        for t in ts { render(t, release: release, into: &buf) }
        // Nie übersteuern
        let peak = buf.reduce(0.0) { max($0, abs($1)) }
        let scale = peak > 0.9 ? 0.9 / peak : 1.0
        var pcm = [Int16](repeating: 0, count: buf.count)
        for i in buf.indices {
            let v = max(-1.0, min(1.0, buf[i] * scale))
            pcm[i] = Int16(v * 32767).littleEndian
        }
        var d = header(bytes: pcm.count * 2)
        d.append(pcm.withUnsafeBufferPointer { Data(buffer: $0) })
        return d
    }

    /// Einen Ton in den Puffer mischen
    private static func render(_ t: Tone, release: Double, into buf: inout [Double]) {
        let n0 = Int(t.start * rate)
        let len = Int((t.dur + release) * rate)
        // Ausklingen: am Ende von `dur` noch etwa 4 %, danach ganz weich auf null
        let decay = exp(-1.0 / (max(0.01, t.dur / 3.2) * rate))
        // Obertöne klingen schneller aus als der Grundton
        let shimmer = exp(-1.0 / (0.07 * rate))
        let twoPi = 2 * Double.pi
        var env = 1.0
        var harm = 1.0
        var phase = 0.0
        for k in 0 ..< len {
            let i = n0 + k
            if i >= buf.count { break }
            let time = Double(k) / rate
            let f = t.f * (1 + (t.glide - 1) * min(1, time / t.dur))
            phase += twoPi * f / rate
            if phase > twoPi { phase -= twoPi }
            let over = 0.5 * sin(2 * phase) + 0.2 * sin(3 * phase)
            let w = sin(phase) + t.bright * harm * over
            // Kosinus-Rampen am Anfang und Ende verhindern Knacken
            var gate = 1.0
            if time < t.attack { gate = 0.5 - 0.5 * cos(Double.pi * time / t.attack) }
            if time > t.dur { gate *= 0.5 + 0.5 * cos(Double.pi * min(1, (time - t.dur) / release)) }
            buf[i] += t.gain * env * gate * w
            env *= decay
            harm *= shimmer
        }
    }

    /// Kopf einer WAV-Datei (16 Bit, mono)
    private static func header(bytes: Int) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        let r = UInt32(rate)
        d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + bytes)); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(r); u32(r * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(bytes))
        return d
    }
}

/// Bereitet einen Player nach dem Abspielen wieder vor (iOS gibt die Vorbereitung am Ende frei, der nächste Ton hakte sonst).
private final class SfxRearm: NSObject, AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { _ = player.prepareToPlay() }
    }
}

/// Vibration über die Taptic Engine. Die Generatoren werden behalten statt bei jedem Aufruf neu erzeugt.
enum Haptics {
    static var enabled = true

    private static var notifier: UINotificationFeedbackGenerator?
    private static var light: UIImpactFeedbackGenerator?
    private static var medium: UIImpactFeedbackGenerator?
    private static var picker: UISelectionFeedbackGenerator?

    /// Taptic Engine vorwärmen, kurz bevor Rückmeldungen zu erwarten sind
    /// (z. B. beim Start einer Lektion oder wenn der Ziffernblock erscheint). Wirkt einige Sekunden.
    static func prepare() {
        guard enabled else { return }
        notification().prepare()
        lightImpact().prepare()
    }

    static func success() {
        guard enabled else { return }
        notification().notificationOccurred(.success)
    }

    static func error() {
        guard enabled else { return }
        notification().notificationOccurred(.error)
    }

    static func tap() {
        guard enabled else { return }
        let g = lightImpact()
        g.impactOccurred()
        g.prepare() // Die nächste Taste folgt oft sofort (Ziffernblock)
    }

    static func bump() {
        guard enabled else { return }
        mediumImpact().impactOccurred()
    }

    /// Feines Ticken beim Wechseln einer Auswahl (z. B. Tagesziel, Uhrzeit)
    static func selection() {
        guard enabled else { return }
        let g = picker ?? UISelectionFeedbackGenerator()
        picker = g
        g.selectionChanged()
    }

    private static func notification() -> UINotificationFeedbackGenerator {
        if let g = notifier { return g }
        let g = UINotificationFeedbackGenerator()
        notifier = g
        return g
    }

    private static func lightImpact() -> UIImpactFeedbackGenerator {
        if let g = light { return g }
        let g = UIImpactFeedbackGenerator(style: .light)
        light = g
        return g
    }

    private static func mediumImpact() -> UIImpactFeedbackGenerator {
        if let g = medium { return g }
        let g = UIImpactFeedbackGenerator(style: .medium)
        medium = g
        return g
    }
}

/// Tägliche Erinnerung: Mitteilungen für die nächsten 7 Tage (iOS behält je App höchstens 64 geplante – 7 genügen,
/// denn bei jedem Öffnen und Speichern wird neu geplant). Heute nur, solange das Tagesziel offen ist; wer heute schon
/// geübt hat, bekommt den Rest bis zum Ziel genannt statt einer Serien-Warnung.
enum Reminder {
    static let prefix = "kk.reminder."
    private static let days = 7
    /// Alle Kennungen, auch die älterer Fassungen, damit nie etwas doppelt ansteht
    private static let ids: [String] = (0 ..< 16).map { Reminder.prefix + String($0) }

    private static let titles = ["Zeit fürs Kopfrechnen", "Kurze Runde?", "Kopfkapital"]
    private static let texts = [
        "Fünf Minuten Kopfrechnen – dein Kopfkapital wartet.",
        "Prozente, Zinsen, Devisen: Eine kurze Lektion hält dich fit.",
        "Taler freut sich auf eine Runde mit dir!",
        "Ein paar Aufgaben am Tag machen den Unterschied.",
        "Dreisatz oder Zinsrechnung? Heute ist ein guter Tag zum Üben.",
        "Bleib im Kopf beweglich – eine Lektion dauert nur ein paar Minuten.",
        "Kleine Übung, große Wirkung: Rechne heute eine Lektion.",
        "Dein Tagesziel wartet. Los geht’s!",
    ]

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(_ s: AppState, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        // Zugestellte Erinnerungen haben sich erledigt, sobald die App wieder benutzt wird
        center.removeDeliveredNotifications(withIdentifiers: ids)
        guard s.settings.reminder else { return }
        let today = Day.str(now)
        let xp = s.todayXP(today)
        let goal = max(1, s.settings.goal)
        let streak = s.streak(today)
        let cal = Calendar.current
        for k in 0 ..< days {
            guard let day = cal.date(byAdding: .day, value: k, to: now) else { continue }
            var dc = cal.dateComponents([.year, .month, .day], from: day)
            dc.hour = min(23, max(0, s.settings.reminderHour))
            dc.minute = min(59, max(0, s.settings.reminderMinute))
            guard let when = cal.date(from: dc), when > now else { continue }
            if k == 0 && xp >= goal { continue } // Tagesziel schon erreicht: heute nicht mehr stören
            let c = UNMutableNotificationContent()
            if k == 0 && xp > 0 {
                c.title = "Fast geschafft!"
                c.body = "Noch \(goal - xp) XP bis zu deinem Tagesziel – eine kurze Lektion genügt."
            } else if k == 0 && streak > 0 {
                c.title = streak == 1 ? "Bleib dran!" : "\(streak) Tage in Folge"
                c.body = streak == 1 ? "Gestern ging’s los – lerne heute weiter, damit deine Serie wächst." : "Halte deine Serie! Ein paar Minuten Kopfrechnen genügen."
            } else if k == 1 && xp > 0 {
                c.title = "Deine Serie: \(streak) \(streak == 1 ? "Tag" : "Tage")"
                c.body = "Mach heute weiter, damit sie wächst!"
            } else if k == days - 1 {
                // Kommt nur an, wenn die App fast eine Woche nicht geöffnet wurde
                c.title = "Lange nicht gesehen"
                c.body = "Taler vermisst dich! Eine kurze Lektion bringt dich wieder in Schwung."
            } else {
                // Text hängt vom Kalendertag ab: wechselt täglich durch alle Texte und bleibt beim Neuplanen gleich
                let n = Int(when.timeIntervalSince1970 / 86_400)
                c.title = titles[n % titles.count]
                c.body = texts[n % texts.count]
            }
            c.sound = .default
            c.threadIdentifier = "kk.reminder"
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
            center.add(UNNotificationRequest(identifier: prefix + String(k), content: c, trigger: trigger))
        }
    }
}
