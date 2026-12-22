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

    public enum Source { case file, copy, new }

    /// Womit die App startet: Eine lesbare Datei zählt immer. Nur ohne sie wird nach der Kopie gefragt.
    public static func launch(file: Data?, copy: () -> AppState?) -> (state: AppState, source: Source) {
        if let s = file.flatMap({ AppState.from(json: $0) }) { return (s, .file) }
        guard var s = copy(), s.hasProgress else { return (AppState(), .new) }
        s.onboarded = true
        return (s, .copy)
    }
}
