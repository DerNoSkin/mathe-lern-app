import AVFoundation
import KopfkapitalCore
import UIKit
import UserNotifications

// Töne (selbst erzeugt, keine Audiodateien), Vibration und die tägliche Erinnerung.

enum Sfx: String, CaseIterable {
    case ok, bad, combo, done, goal, tap
}

final class SoundPlayer {
    static let shared = SoundPlayer()
    var enabled = true
    private var players: [Sfx: AVAudioPlayer] = [:]
    private var sessionReady = false

    func play(_ s: Sfx) {
        guard enabled else { return }
        if !sessionReady {
            // „ambient“: respektiert den Lautlos-Schalter und unterbricht keine Musik
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            sessionReady = true
        }
        if players[s] == nil, let p = try? AVAudioPlayer(data: Self.wav(for: s)) {
            p.prepareToPlay()
            players[s] = p
        }
        guard let p = players[s] else { return }
        p.currentTime = 0
        p.play()
    }

    private struct Tone {
        let f: Double, start: Double, dur: Double
        var wave = "sine"
        var gain = 0.12
    }

    /// Gleiche Töne wie die WebAudio-Klänge der Web-Version.
    private static func tones(_ s: Sfx) -> [Tone] {
        switch s {
        case .ok: return [Tone(f: 660, start: 0, dur: 0.12, wave: "triangle"), Tone(f: 990, start: 0.09, dur: 0.2, wave: "triangle")]
        case .bad: return [Tone(f: 233, start: 0, dur: 0.16, wave: "square", gain: 0.035), Tone(f: 196, start: 0.13, dur: 0.24, wave: "square", gain: 0.035)]
        case .combo: return [Tone(f: 784, start: 0, dur: 0.09, wave: "triangle"), Tone(f: 988, start: 0.07, dur: 0.09, wave: "triangle"), Tone(f: 1319, start: 0.14, dur: 0.22, wave: "triangle")]
        case .done: return [523.0, 659, 784, 1047].enumerated().map { Tone(f: $1, start: Double($0) * 0.09, dur: 0.24, wave: "triangle", gain: 0.1) }
        case .goal: return [659.0, 784, 988, 1319].enumerated().map { Tone(f: $1, start: Double($0) * 0.11, dur: 0.32, wave: "triangle", gain: 0.1) }
        case .tap: return [Tone(f: 1100, start: 0, dur: 0.03, gain: 0.025)]
        }
    }

    private static func wav(for s: Sfx) -> Data {
        let rate = 44100.0
        let ts = tones(s)
        let total = (ts.map { $0.start + $0.dur }.max() ?? 0.1) + 0.05
        var buf = [Double](repeating: 0, count: Int(total * rate))
        for t in ts {
            let n0 = Int(t.start * rate), n = Int((t.dur + 0.03) * rate)
            for k in 0 ..< n where n0 + k < buf.count {
                let time = Double(k) / rate
                let ph = (t.f * time).truncatingRemainder(dividingBy: 1)
                let w: Double
                switch t.wave {
                case "triangle": w = 1 - 4 * abs(ph - 0.5)
                case "square": w = ph < 0.5 ? 1 : -1
                default: w = sin(2 * .pi * ph)
                }
                // Hüllkurve: schnell an (15 ms), dann exponentiell aus
                let env: Double
                if time < 0.015 { env = 0.0001 * pow(t.gain / 0.0001, time / 0.015) }
                else if time < t.dur { env = t.gain * pow(0.0001 / t.gain, (time - 0.015) / max(0.001, t.dur - 0.015)) }
                else { env = 0 }
                buf[n0 + k] += w * env
            }
        }
        var pcm = Data(capacity: buf.count * 2)
        for v in buf {
            var x = Int16(max(-1, min(1, v * 2.2)) * 32000).littleEndian
            withUnsafeBytes(of: &x) { pcm.append(contentsOf: $0) }
        }
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count)); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate) * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count)); d.append(pcm)
        return d
    }
}

enum Haptics {
    static var enabled = true

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func bump() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}

/// Tägliche Erinnerung: Mitteilungen für die nächsten 7 Tage, heute nur, wenn das Tagesziel noch offen ist.
enum Reminder {
    static let prefix = "kk.reminder."

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(_ s: AppState, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0 ..< 8).map { prefix + String($0) })
        guard s.settings.reminder else { return }
        let today = Day.str(now)
        let streak = s.streak(today)
        let cal = Calendar.current
        let texts = [
            "Fünf Minuten Kopfrechnen – dein Kopfkapital wartet.",
            "Prozente, Zinsen, Devisen: Eine kurze Lektion hält dich fit.",
            "Zeit für eine Runde Kopfrechnen. Taler freut sich auf dich!",
            "Ein paar Aufgaben am Tag machen den Unterschied.",
        ]
        for k in 0 ..< 7 {
            guard let day = cal.date(byAdding: .day, value: k, to: now) else { continue }
            var dc = cal.dateComponents([.year, .month, .day], from: day)
            dc.hour = s.settings.reminderHour
            dc.minute = s.settings.reminderMinute
            guard let when = cal.date(from: dc), when > now else { continue }
            if k == 0 && s.todayXP(today) >= s.settings.goal { continue }
            let c = UNMutableNotificationContent()
            c.title = "Kopfkapital"
            if k == 0 && streak > 0 {
                c.body = streak == 1 ? "Deine Serie hat begonnen – lerne heute weiter, damit sie wächst." : "Halte deine Serie von \(streak) Tagen! Ein paar Minuten genügen."
            } else if k == 1 && s.todayXP(today) > 0 {
                c.body = "Deine Serie: \(max(1, streak)) \(streak == 1 ? "Tag" : "Tage"). Mach heute weiter!"
            } else {
                c.body = texts[(k + Int(Day.weekday(Day.str(day)))) % texts.count]
            }
            c.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
            center.add(UNNotificationRequest(identifier: prefix + String(k), content: c, trigger: trigger))
        }
    }
}
