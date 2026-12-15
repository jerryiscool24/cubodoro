import FamilyControls
import SwiftUI
import UIKit

/// The system's app picker over the app, with Cancel and Done.
@available(iOS 16.0, *)
@MainActor
enum AllowListPicker {
  struct CannotPresent: Error {}

  /// Opens the picker on `selection` and waits for the user: what they
  /// picked, or nil if they cancelled.
  static func present(
    on selection: FamilyActivitySelection
  ) async throws -> FamilyActivitySelection? {
    guard let presenter = topViewController() else { throw CannotPresent() }
    return await withCheckedContinuation { continuation in
      var waiting: CheckedContinuation<FamilyActivitySelection?, Never>? = continuation
      let view = AllowListPickerView(selection: selection) { [weak presenter] picked in
        presenter?.dismiss(animated: true)
        // Once, however often a button is tapped while the picker closes.
        waiting?.resume(returning: picked)
        waiting = nil
      }
      let controller = UIHostingController(rootView: view)
      // No swipe down, which would not say whether to keep the changes.
      controller.isModalInPresentation = true
      presenter.present(controller, animated: true)
    }
  }

  private static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap(\.windows)
    var top = windows.first(where: \.isKeyWindow)?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top?.isBeingDismissed == true ? top?.presentingViewController : top
  }
}

@available(iOS 16.0, *)
private struct AllowListPickerView: View {
  @State var selection: FamilyActivitySelection
  let onClose: (FamilyActivitySelection?) -> Void

  var body: some View {
    NavigationStack {
      FamilyActivityPicker(
        headerText: "These apps stay open while you focus. Add Phone, Messages "
          + "and anything else you need, up to 50 apps.",
        selection: $selection
      )
      .navigationTitle("Allowed apps")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { onClose(nil) }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { onClose(selection) }
        }
      }
    }
  }
}
