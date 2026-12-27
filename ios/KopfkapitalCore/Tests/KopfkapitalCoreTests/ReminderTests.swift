import Foundation
import XCTest
@testable import KopfkapitalCore

/// Zeitpunkt in der lokalen Zeitzone: at("2026-12-21", 15, 30)
private func at(_ day: String, _ h: Int, _ m: Int = 0) -> Date {
    Day.calendar.date(bySettingHour: h, minute: m, second: 0, of: Day.parse(day))!
}

final class ReminderTests: XCTestCase {
    private let today = "2026-12-21"

    private func state(xpToday: Int = 0, streakBefore: Int = 0, on: Bool = true) -> AppState {
        var s = AppState(today: "2026-12-01")
        s.settings.reminder = on
        s.settings.reminderHour = 19
        s.settings.reminderMinute = 30
        if xpToday > 0 { s.addDay(xp: xpToday, n: 1, today: today) }
        for k in 0 ..< streakBefore { s.addDay(xp: 20, n: 2, today: Day.add(today, -1 - k)) }
        return s
    }

    func testOffMeansNoReminders() {
        XCTAssertEqual(ReminderPlan.entries(state(on: false), now: at(today, 15)), [])
    }

    func testSevenDaysAtTheChosenTime() {
        let e = ReminderPlan.entries(state(), now: at(today, 15))
        XCTAssertEqual(e.map(\.offset), Array(0 ..< 7))
        for x in e { XCTAssertEqual(x.when, at(Day.add(today, x.offset), 19, 30)) }
        XCTAssertEqual(e.last?.title, "Lange nicht gesehen")
        // Uhrzeit heute schon vorbei: erst ab morgen
        XCTAssertEqual(ReminderPlan.entries(state(), now: at(today, 20)).map(\.offset), Array(1 ..< 7))
    }

    func testTodayDependsOnGoalAndStreak() {
        let now = at(today, 15)
        XCTAssertEqual(ReminderPlan.entries(state(xpToday: 20), now: now).first?.offset, 1, "Tagesziel erreicht: heute nicht stören")
        let partly = ReminderPlan.entries(state(xpToday: 5), now: now)[0]
        XCTAssertEqual(partly.title, "Fast geschafft!")
        XCTAssert(partly.body.contains("Noch 15 XP"))
        XCTAssertEqual(ReminderPlan.entries(state(streakBefore: 1), now: now)[0].title, "Bleib dran!")
        XCTAssertEqual(ReminderPlan.entries(state(streakBefore: 4), now: now)[0].title, "4 Tage in Folge")
        XCTAssertEqual(ReminderPlan.entries(state(xpToday: 20, streakBefore: 4), now: now)[0].title, "Deine Serie: 5\u{00A0}Tage")
        XCTAssertEqual(ReminderPlan.entries(state(xpToday: 20), now: now)[0].title, "Deine Serie: 1\u{00A0}Tag")
    }

    /// Kostenlose Apple-ID: am Tag davor und am Ablauftag Bescheid geben, danach noch einmal und dann Ruhe.
    func testExpiringInstallationIsAnnounced() {
        let e = ReminderPlan.entries(state(), now: at(today, 15), expires: at("2026-12-24", 21))
        XCTAssertEqual(e.map(\.offset), [0, 1, 2, 3, 4])
        XCTAssertFalse(e[1].title.contains("läuft"))
        XCTAssertEqual(e[2].title, "Kopfkapital läuft morgen ab")
        XCTAssertEqual(e[3].title, "Kopfkapital läuft heute ab")
        XCTAssertEqual(e[4].title, "Kopfkapital braucht deinen Mac")
        // Läuft die App vor der Erinnerungszeit ab, kommt am selben Tag schon „abgelaufen“
        let f = ReminderPlan.entries(state(), now: at(today, 15), expires: at("2026-12-22", 9))
        XCTAssertEqual(f.map(\.title), ["Kopfkapital läuft morgen ab", "Kopfkapital braucht deinen Mac"])
        // Auch wenn das Tagesziel heute schon erreicht ist
        XCTAssertEqual(ReminderPlan.entries(state(xpToday: 50), now: at(today, 15), expires: at("2026-12-22", 9)).first?.offset, 0)
    }

    // MARK: Laufzeit der Installation

    private func profile(_ date: String) -> Data {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>Name</key><string>iOS Team Provisioning Profile: de.kopfkapital</string>
        <key>ExpirationDate</key><date>\(date)</date><key>TimeToLive</key><integer>7</integer></dict></plist>
        """
        // Vor und nach der Liste stehen binäre Signaturdaten
        return Data([0x30, 0x82, 0x1F, 0xFF, 0x00, 0x3C]) + Data(xml.utf8) + Data([0xA0, 0x82, 0x00, 0x3C, 0x2F])
    }

    func testExpirationIsReadFromTheSignedProfile() {
        XCTAssertEqual(InstallationTerm.expiration(inProfile: profile("2026-12-28T13:05:00Z")),
                       ISO8601DateFormatter().date(from: "2026-12-28T13:05:00Z"))
        XCTAssertNil(InstallationTerm.expiration(inProfile: Data("<plist".utf8)))
        XCTAssertNil(InstallationTerm.expiration(inProfile: Data([0x30, 0x82])))
        XCTAssertNil(InstallationTerm.expiration(inProfile: Data()))
    }

    func testInstallationInfoText() {
        let now = at(today, 15)
        XCTAssertNil(InstallationTerm.info(expires: nil, now: now))
        XCTAssertNil(InstallationTerm.info(expires: at("2027-12-01", 12), now: now), "Jahresprofil: kein Hinweis")
        let week = InstallationTerm.info(expires: at("2026-12-28", 14, 5), now: now)
        XCTAssertEqual(week?.title, "Läuft in 7 Tagen ab")
        XCTAssertEqual(week?.until, "28. Dezember 2026, 14:05 Uhr")
        XCTAssertEqual(week?.urgent, false)
        XCTAssertEqual(InstallationTerm.info(expires: at("2026-12-22", 9), now: now)?.title, "Läuft morgen um 09:00 Uhr ab")
        XCTAssertEqual(InstallationTerm.info(expires: at("2026-12-21", 18), now: now)?.title, "Läuft heute um 18:00 Uhr ab")
        XCTAssertEqual(InstallationTerm.info(expires: at("2026-12-22", 9), now: now)?.urgent, true)
        XCTAssertEqual(InstallationTerm.info(expires: at("2026-12-20", 9), now: now)?.title, "Installation abgelaufen")
    }
}
