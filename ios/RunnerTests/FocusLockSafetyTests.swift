import FamilyControls
import Foundation
import Testing

@testable import Runner

/// What keeps the lock from outliving its session or its permission, as far
/// as it can be told without Screen Time access.
struct FocusLockSafetyTests {
  // 2026-12-12 10:31 UTC.
  private let end = Date(timeIntervalSince1970: 1_797_071_460)
  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }

  private func window(minutes: Double) throws -> DateInterval {
    let window = MonitoringWindow(
      until: end, now: end.addingTimeInterval(-minutes * 60), calendar: calendar)
    return DateInterval(
      start: try #require(calendar.date(from: window.start)),
      end: try #require(calendar.date(from: window.end)))
  }

  @Test(arguments: [0.5, 5, 10, 15])
  func shortSessionIsWatchedFromThePastToItsEnd(minutes: Double) throws {
    let window = try window(minutes: minutes)
    #expect(window.end == end)
    #expect(window.duration == 16 * 60)
  }

  @Test func longSessionIsWatchedFromNowToItsEnd() throws {
    let window = try window(minutes: 25)
    #expect(window.end == end)
    #expect(window.duration == 25 * 60)
  }

  @Test func windowAcrossMidnightKeepsItsDates() {
    // Until 2026-12-13 00:05 UTC.
    let window = MonitoringWindow(
      until: Date(timeIntervalSince1970: 1_797_120_300),
      now: Date(timeIntervalSince1970: 1_797_120_000), calendar: calendar)
    #expect(window.start.day == 12)
    #expect(window.start.hour == 23)
    #expect(window.start.minute == 49)
    #expect(window.end.day == 13)
    #expect(window.end.hour == 0)
  }

  @Test func endWithAFractionOfASecondIsRoundedUp() {
    let window = MonitoringWindow(
      until: end.addingTimeInterval(0.2), now: end, calendar: calendar)
    #expect(window.end.second == 1)
  }

  @Test func storedEndIsOverOnlyOnceReachedOrMissing() throws {
    let suite = "focus-lock-tests"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let stored = FocusLockEnd(defaults: defaults)

    #expect(stored.isOver(at: end))
    stored.save(end)
    #expect(stored.date == end)
    #expect(!stored.isOver(at: end.addingTimeInterval(-60)))
    #expect(stored.isOver(at: end.addingTimeInterval(-1)))
    #expect(stored.isOver(at: end.addingTimeInterval(60)))
    stored.save(nil)
    #expect(stored.date == nil)
  }

  @Test func shieldSaysWhenFocusEnds() {
    let utc = TimeZone(identifier: "UTC")!
    let german = Locale(identifier: "de_DE")
    #expect(
      ShieldText.title(until: end, locale: german, timeZone: utc)
        == "Focusing until 10:31")
    #expect(
      ShieldText.title(until: nil, locale: german, timeZone: utc) == "Focusing")
  }

  /// Whether each of `statuses`, seen in order, is a permission taken back.
  private func revocations(in statuses: [AuthorizationStatus]) -> [Bool] {
    var watch = RevocationWatch()
    return statuses.map { watch.isRevoked(by: $0) }
  }

  @Test func statusNotDeterminedAtLaunchIsNoRevocation() {
    #expect(revocations(in: [.notDetermined, .approved]) == [false, false])
  }

  @Test(arguments: [AuthorizationStatus.denied, .notDetermined])
  func leavingApprovedIsOneRevocationEachTime(status: AuthorizationStatus) {
    #expect(
      revocations(in: [.approved, status, status, .approved, status])
        == [false, true, false, false, true])
  }

  @Test func statusDeniedAtLaunchIsARevocation() {
    #expect(revocations(in: [.denied, .denied]) == [true, false])
  }
}
