import Foundation

/// The time the Device Activity Monitor watches, so it is called at a
/// session's end.
///
/// The system refuses to watch for less than 15 minutes but takes a start in
/// the past, so a shorter session is watched from before it began. The dates
/// are written out in full: a bare time of day breaks across midnight.
struct MonitoringWindow {
  /// A minute over the system's minimum.
  private static let shortest: TimeInterval = 16 * 60

  let start: DateComponents
  let end: DateComponents

  init(until end: Date, now: Date, calendar: Calendar = Calendar(identifier: .gregorian)) {
    // Components hold whole seconds; up, so the end is never called early.
    let end = Date(timeIntervalSince1970: end.timeIntervalSince1970.rounded(.up))
    let start = min(now, end.addingTimeInterval(-Self.shortest))
    let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
    self.start = calendar.dateComponents(parts, from: start)
    self.end = calendar.dateComponents(parts, from: end)
  }
}
