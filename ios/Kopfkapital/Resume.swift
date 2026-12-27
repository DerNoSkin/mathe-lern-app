import KopfkapitalCore
import SwiftUI
import UIKit

// Unterbrochene Lektion: iOS beendet Apps im Hintergrund. Eine angefangene Lektion liegt deshalb nach jeder Antwort als
// Datei neben dem Lernstand, und der Lernpfad bietet beim nächsten Öffnen an, sie fortzusetzen.

/// Die Datei mit der angefangenen Lektion. Umwandeln und Schreiben laufen im Hintergrund, damit keine Antwort darauf wartet.
final class LessonFile {
    /// nil im Vorführmodus: Dann wird nichts gespeichert
    private let url: URL?
    private let queue = DispatchQueue(label: "kopfkapital.lesson", qos: .utility)

    init(_ url: URL?) { self.url = url }

    /// Beschädigt oder aus einer älteren Version: gleich löschen, es gibt dann nur nichts fortzusetzen
    func read() -> SavedLesson? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        let saved = SavedLesson(data: data)
        if saved == nil { write(nil) }
        return saved
    }

    func write(_ lesson: SavedLesson?) {
        guard let url else { return }
        queue.async {
            guard let data = lesson?.data() else {
                try? FileManager.default.removeItem(at: url)
                return
            }
            // Dieselbe Schutzklasse wie beim Lernstand (siehe `Store.write`)
            if (try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) == nil {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    /// Warten, bis alles geschrieben ist (danach hält iOS die App an)
    func finish() { queue.sync {} }
}

// Es gibt einen Platz auf dem Gerät. Solange `interrupted` gesetzt ist, liegt dort die unterbrochene Lektion; mit der ersten
// Antwort gehört er der laufenden.
extension Store {
    /// Angebot „Weitermachen?“ (nil: keins oder nicht mehr gültig)
    var unfinished: SavedLesson? { interrupted.flatMap { $0.isValid(state) ? $0 : nil } }

    /// Laufende Lektion sichern: nach jeder Antwort, nach einem Tipp und wenn die App in den Hintergrund geht
    func keepLesson() {
        guard screen == .lesson, let l = lesson, let s = SavedLesson(l, state: state) else { return }
        if interrupted != nil { interrupted = nil }
        lessonFile.write(s)
    }

    func resumeLesson() {
        guard screen != .lesson else { return }
        guard let s = unfinished else { return dropLesson() }
        interrupted = nil
        open(s.resumed())
    }

    /// Gesicherte Lektion verwerfen
    func dropLesson() {
        interrupted = nil
        lessonFile.write(nil)
    }

    /// Lektion ist beendet: Ihr Platz ist wieder frei – außer es liegt noch eine ältere unterbrochene darin
    func releaseLesson() {
        if interrupted == nil { lessonFile.write(nil) }
    }
}

/// Karte unter der Kopfzeile des Lernpfads. Sie bleibt beim Scrollen stehen, denn der Pfad öffnet sich bei der aktuellen Lektion.
struct ResumeCard: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var asking = false

    var body: some View {
        let saved = store.unfinished
        ZStack {
            if let l = saved?.lesson {
                card(l)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.opacity)
            }
        }
        .animation(Motion.fade, value: saved == nil)
        .alert(tr("Lektion verwerfen?"), isPresented: $asking) {
            Button(tr("Verwerfen"), role: .destructive) { store.dropLesson() }
            Button(tr("Behalten"), role: .cancel) {}
        } message: {
            Text(tr("Die angefangene Lektion lässt sich dann nicht mehr fortsetzen."))
        }
        // Ein offener Dialog stünde dem Schnellstart im Weg (wie das Blatt im Lernpfad, auch hier ohne Animation)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { asking = false }
        }
    }

    private func card(_ l: LessonSession) -> some View {
        let name = Self.title(l)
        return HStack(spacing: 0) {
            Button {
                Haptics.tap()
                store.resumeLesson()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(K.pri))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Weitermachen?")).font(rounded(17)).foregroundColor(K.ink)
                        Text(name).font(.system(size: 14)).foregroundColor(K.ink2).lineLimit(1).minimumScaleFactor(0.85)
                        HStack(spacing: 8) {
                            Meter(value: l.progress, height: 8)
                            Text("\(l.done) / \(l.slots)").font(rounded(13, .semibold).monospacedDigit()).foregroundColor(K.ink3).fixedSize()
                        }
                    }
                }
                .padding(.vertical, 12)
                .padding(.leading, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(tr("Weitermachen: %a, \(l.done) von \(l.slots) Aufgaben geschafft", name))
            Button { asking = true } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(K.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(tr("Lektion verwerfen"))
        }
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(K.sheet))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(K.line, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.1), radius: 12, y: 6)
    }

    private static let names = ["train": de("Tagestraining"), "mistakes": de("Fehler wiederholen"), "exam": de("Probeprüfung"), "jump": de("Einstufungstest"),
                                "custom": de("Eigenes Training")]

    /// Neue Arten von Lektionen laufen mit: nach dem Thema benannt, sonst schlicht „Training“
    private static func title(_ l: LessonSession) -> String {
        if let u = l.unit, l.kind == .review { return tr("Tresor: %a", tr(Curriculum.units[u].title)) }
        if let name = names[l.kind.rawValue] { return tr(name) }
        guard let id = l.skill else { return tr("Training") }
        let skill = tr(Curriculum.skill(id).title)
        return l.kind == .skill ? tr("%a · Stufe \(l.lv)", skill) : skill
    }
}
