import FamilyControls
import Foundation

/// The allow list as the opaque string the Dart side stores.
@available(iOS 16.0, *)
extension FamilyActivitySelection {
  struct Unreadable: Error {}

  /// Reads `encoded`, or nothing picked if it is nil. Categories are picked
  /// as their apps, the only thing a shield can leave out.
  init(encoded: String?) throws {
    guard let encoded else {
      self.init(includeEntireCategory: true)
      return
    }
    guard let data = Data(base64Encoded: encoded) else { throw Unreadable() }
    self = try JSONDecoder().decode(Self.self, from: data)
  }

  func encoded() throws -> String {
    try JSONEncoder().encode(self).base64EncodedString()
  }
}
