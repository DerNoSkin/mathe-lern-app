import Foundation

// Sicherheitskopie des Lernstands: Sie liegt im Schlüsselbund und übersteht so auch das Löschen der App.
// Hier stehen nur die Regeln; gelesen und geschrieben wird in Vault.swift.

public enum VaultPlan {
    public enum Action { case write, delete, keep }

    /// Was mit der Kopie geschieht, wenn dieser Stand gesichert wird. Ein leerer Stand überschreibt nie eine gute Kopie;
    /// gelöscht wird sie nur nach ausdrücklichem Zurücksetzen, damit der alte Stand dann nicht wiederkommt.
    public static func action(for s: AppState) -> Action {
        if s.hasProgress { return .write }
        return s.resetAt > 0 ? .delete : .keep
    }

    /// Ergebnis eines Leseversuchs. `locked`: Es liegt etwas da, lässt sich aber nicht lesen – vor dem ersten Entsperren
    /// nach einem Neustart sind Datei und Schlüsselbund noch gesperrt, und iOS kann die App dann schon vorab starten.
    public enum Stored<T> { case missing, locked, found(T) }

    public enum Source { case file, copy, new, waiting }

    /// Womit die App startet: Eine lesbare Datei zählt immer. Nur ohne sie wird nach der Kopie gefragt.
    /// Ist etwas gesperrt, wird gewartet statt neu begonnen. `final`: letzter Versuch nach dem Entsperren – die App bleibt nie hängen.
    public static func launch(file: Stored<Data>, copy: () -> Stored<AppState>, final: Bool) -> (state: AppState, source: Source) {
        if case let .found(data) = file, let s = AppState.from(json: data) { return (s, .file) }
        if case .locked = file, !final { return (AppState(), .waiting) }
        switch copy() {
        case var .found(s) where s.hasProgress:
            s.onboarded = true
            return (s, .copy)
        case .locked where !final: return (AppState(), .waiting)
        default: return (AppState(), .new)
        }
    }
}
