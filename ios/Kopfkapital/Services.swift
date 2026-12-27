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
/// Im Hintergrund und bei ausgeschalteten Tönen ist sie freigegeben, damit die Tonausgabe des iPhones schlafen kann.
/// Sitzung und Player gehören der eigenen Warteschlange: Einschalten dauert manchmal spürbar und hielte sonst
/// die Oberfläche an.
final class SoundPlayer {
    static let shared = SoundPlayer()

    /// Töne an/aus (Einstellung; nur vom Hauptthread aus setzen)
    var enabled = false {
        didSet {
            guard enabled != oldValue else { return }
            let on = enabled
            queue.async {
                self.wanted = on
                self.update()
            }
        }
    }

    private let queue = DispatchQueue(label: "kopfkapital.sfx", qos: .userInitiated)
    private var observers: [NSObjectProtocol] = []

    // Alles Weitere wird nur auf `queue` benutzt
    private var wanted = false
    private var away = false
    private var interrupted = false
    /// Sitzung aktiv und Player vorbereitet
    private var ready = false
    private var pools: [Sfx: [AVAudioPlayer]] = [:]
    private var nextSlot: [Sfx: Int] = [:]

    private init() {
        observe(UIApplication.didEnterBackgroundNotification) { me, _ in me.away = true }
        // Schon beim Zurückkehren bereitstellen, damit der erste Ton nicht darauf warten muss
        observe(UIApplication.willEnterForegroundNotification) { me, _ in me.away = false }
        // Das Ende einer Unterbrechung wird nicht immer gemeldet (z. B. wenn die App im Hintergrund war)
        observe(UIApplication.didBecomeActiveNotification) { me, _ in
            me.away = false
            me.interrupted = false
        }
        // Anruf, Wecker, Siri: iOS hat die Sitzung beendet. Danach neu einschalten, sonst bleiben Töne stumm
        observe(AVAudioSession.interruptionNotification) { me, type in
            me.ready = false
            me.interrupted = type != AVAudioSession.InterruptionType.ended.rawValue
        }
        // Audiodienste wurden neu gestartet: alle Player sind ungültig und werden neu angelegt
        observe(AVAudioSession.mediaServicesWereResetNotification) { me, _ in
            me.pools = [:]
            me.nextSlot = [:]
            me.ready = false
        }
    }

    /// Ereignis auf der Warteschlange vermerken, danach Sitzung und Player nachziehen.
    /// Der zweite Wert ist die Art der Unterbrechung (sonst nil).
    private func observe(_ name: Notification.Name, _ change: @escaping (SoundPlayer, UInt?) -> Void) {
        let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
            guard let self else { return }
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            self.queue.async {
                change(self, type)
                self.update()
            }
        }
        observers.append(token)
    }

    func play(_ s: Sfx) {
        guard enabled else { return }
        let latest = DispatchTime.now() + 0.5
        queue.async {
            if !self.ready {
                self.interrupted = false
                self.update()
            }
            // Lieber kein Ton als einer, der hinterherhinkt
            guard self.ready, DispatchTime.now() < latest, let p = self.nextPlayer(s) else { return }
            p.currentTime = 0
            if !p.play() {
                // Sitzung unbemerkt verloren: neu einschalten und einmal neu versuchen
                self.ready = false
                self.update()
                guard self.ready, p.play() else { return }
            }
            // iOS gibt die Vorbereitung nach dem Ausklingen frei; ohne neue Vorbereitung hakte der nächste Ton
            self.queue.asyncAfter(deadline: .now() + p.duration + 0.1) {
                if self.ready && !p.isPlaying { p.prepareToPlay() }
            }
        }
    }

    /// Freien Player nehmen; sind alle belegt, reihum den ältesten neu starten
    private func nextPlayer(_ s: Sfx) -> AVAudioPlayer? {
        guard let pool = pools[s], !pool.isEmpty else { return nil }
        let first = (nextSlot[s] ?? 0) % pool.count
        var pick = first
        for k in 0 ..< pool.count where !pool[(first + k) % pool.count].isPlaying {
            pick = (first + k) % pool.count
            break
        }
        nextSlot[s] = (pick + 1) % pool.count
        return pool[pick]
    }

    /// Sitzung passend zum Zustand ein- oder ausschalten. Scheitert das Einschalten (z. B. während eines Anrufs),
    /// versucht es das nächste Ereignis oder der nächste Ton wieder.
    private func update() {
        let on = wanted && !away && !interrupted
        guard on != ready else { return }
        if on { activate() } else { release() }
    }

    private func activate() {
        let session = AVAudioSession.sharedInstance()
        do {
            // „ambient“: respektiert den Lautlos-Schalter und unterbricht keine Musik. Nur einschalten, wenn das geklappt
            // hat – mit der Standardkategorie verstummte die Musik anderer Apps.
            try session.setCategory(.ambient, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            return
        }
        for s in Sfx.allCases {
            let pool = pools[s] ?? SoundPlayer.makePool(s)
            pools[s] = pool
            for p in pool { p.prepareToPlay() }
        }
        ready = true
    }

    /// Player anhalten (sie bleiben im Speicher) und die Tonausgabe freigeben
    private func release() {
        ready = false
        for pool in pools.values {
            for p in pool { p.stop() }
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: [])
    }

    private static func makePool(_ s: Sfx) -> [AVAudioPlayer] {
        let data = wav(for: s)
        let count: Int
        switch s {
        case .tap: count = 4
        case .ok, .bad: count = 2
        default: count = 1
        }
        return (0 ..< count).compactMap { _ in try? AVAudioPlayer(data: data) }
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

/// Beim Nachdenken über einer Aufgabe soll der Bildschirm nicht ausgehen. Er bleibt höchstens zwei Minuten nach der letzten
/// Aufgabe oder Eingabe an, danach gilt wieder die automatische Sperre – liegt das iPhone vergessen da, geht es also aus.
@MainActor
enum StayAwake {
    private static var end: DispatchWorkItem?

    static func poke() {
        end?.cancel()
        guard !Energy.shared.saving else { return stop() }
        if !UIApplication.shared.isIdleTimerDisabled { UIApplication.shared.isIdleTimerDisabled = true }
        let w = DispatchWorkItem { stop() }
        end = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 120, execute: w)
    }

    static func stop() {
        end?.cancel()
        end = nil
        if UIApplication.shared.isIdleTimerDisabled { UIApplication.shared.isIdleTimerDisabled = false }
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

    /// Eine Antwort steht da, gleich wird geprüft: So kommt „richtig“ oder „falsch“ ohne Verzögerung
    static func expectResult() {
        guard enabled else { return }
        notification().prepare()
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

/// Trägt die geplanten Erinnerungen (siehe `ReminderPlan`) beim System ein. iOS behält je App höchstens 64 geplante
/// Mitteilungen – 7 genügen, denn bei jedem Öffnen und Speichern wird neu geplant. Mit dem System gesprochen wird nur,
/// wenn sich der Plan geändert hat. Alles läuft auf dem Hauptthread.
enum Reminder {
    static let prefix = "kk.reminder."
    /// Alle Kennungen, auch die älterer Fassungen, damit nie etwas doppelt ansteht
    private static let ids: [String] = (0 ..< 16).map { Reminder.prefix + String($0) }

    private static var plan: [ReminderPlan.Entry] = []
    /// `plan` steht so beim System. Nach dem Start ist das unbekannt, deshalb wird dann einmal eingetragen.
    private static var entered = false

    static func reschedule(_ s: AppState, now: Date = Date()) {
        let new = ReminderPlan.entries(s, now: now, expires: Installation.expires)
        guard !entered || new != plan else { return }
        plan = new
        enter()
    }

    private static func enter() {
        entered = true
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        // Zugestellte Erinnerungen haben sich erledigt, sobald die App wieder benutzt wird
        center.removeDeliveredNotifications(withIdentifiers: ids)
        for e in plan {
            let c = UNMutableNotificationContent()
            c.title = e.title
            c.body = e.body
            c.sound = .default
            c.threadIdentifier = "kk.reminder"
            let when = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute], from: e.when)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            center.add(UNNotificationRequest(identifier: prefix + String(e.offset), content: c, trigger: trigger)) { error in
                // Abgelehnt (z. B. Mitteilungen in den Einstellungen ausgeschaltet): beim nächsten Mal wieder versuchen
                guard error != nil else { return }
                DispatchQueue.main.async { entered = false }
            }
        }
    }

    /// Fragt nach der Erlaubnis, falls das hier noch nie geschehen ist. `done(false)`: abgelehnt.
    static func askIfNeverAsked(_ done: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return DispatchQueue.main.async { done(true) } }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                DispatchQueue.main.async {
                    if ok { enter() }
                    done(ok)
                }
            }
        }
    }
}

/// Laufzeit dieser Installation. Mit der kostenlosen Apple-ID stellt Apple ein Profil für 7 Tage aus; danach startet
/// die App erst wieder, wenn sie vom Mac neu aufgespielt wurde.
enum Installation {
    /// Ablaufdatum aus dem eingebetteten Signierprofil (nil im Simulator)
    static let expires: Date? = {
        // Vorführmodus: so sieht die letzte Nacht vor dem Ablauf aus
        if Demo.scene == "expiry" { return Date().addingTimeInterval(20 * 3600) }
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return InstallationTerm.expiration(inProfile: data)
    }()

    /// Hinweis fürs Profil (nil bei langer oder unbekannter Laufzeit)
    static var info: InstallationTerm.Info? { InstallationTerm.info(expires: expires) }

    /// Version der App, z. B. „1.1“
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
}
