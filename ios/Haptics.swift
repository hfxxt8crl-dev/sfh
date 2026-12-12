import UIKit

/// Light haptic feedback, switchable in Settings.
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notify = UINotificationFeedbackGenerator()
    static func tap() { if Settings.shared.haptics { light.impactOccurred() } }
    static func thud() { if Settings.shared.haptics { heavy.impactOccurred() } }
    static func success() { if Settings.shared.haptics { notify.notificationOccurred(.success) } }
    static func failure() { if Settings.shared.haptics { notify.notificationOccurred(.error) } }
}
