import Foundation

/// What the shield says over a blocked app.
enum ShieldText {
  static let subtitle =
    "Your focus session is still on. Open Cubodoro to end it early."
  static let button = "OK"

  /// "Focusing until 10:31", in the user's time format, or without the time
  /// if it isn't known.
  static func title(
    until end: Date?, locale: Locale = .current, timeZone: TimeZone = .current
  ) -> String {
    guard let end else { return "Focusing" }
    let format = DateFormatter()
    format.locale = locale
    format.timeZone = timeZone
    format.dateStyle = .none
    format.timeStyle = .short
    return "Focusing until \(format.string(from: end))"
  }
}
