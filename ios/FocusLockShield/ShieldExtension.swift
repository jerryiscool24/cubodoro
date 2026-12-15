import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Draws the shield over a blocked app in Cubodoro's colours. The system
/// takes only texts, colours and an icon.
final class ShieldExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration {
    shield
  }

  override func configuration(
    shielding application: Application, in category: ActivityCategory
  ) -> ShieldConfiguration {
    shield
  }

  private var shield: ShieldConfiguration {
    // As `ground`, `ink`, `mutedInk` and `accent` in `ui/core/theme.dart`.
    let ground = UIColor(red: 0x0E / 255, green: 0x0F / 255, blue: 0x12 / 255, alpha: 1)
    let ink = UIColor(red: 0xF2 / 255, green: 0xF3 / 255, blue: 0xF5 / 255, alpha: 1)
    let mutedInk = UIColor(red: 0x9E / 255, green: 0xA2 / 255, blue: 0xAA / 255, alpha: 1)
    let accent = UIColor(red: 0xFF / 255, green: 0x6A / 255, blue: 0x3D / 255, alpha: 1)
    return ShieldConfiguration(
      backgroundColor: ground,
      icon: UIImage(systemName: "cube.fill")?
        .withTintColor(accent, renderingMode: .alwaysOriginal),
      title: .init(text: ShieldText.title(until: FocusLockEnd().date), color: ink),
      subtitle: .init(text: ShieldText.subtitle, color: mutedInk),
      primaryButtonLabel: .init(text: ShieldText.button, color: ground),
      primaryButtonBackgroundColor: accent)
  }
}
