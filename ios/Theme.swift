import UIKit

/// Colours, scaling and small UI factories shared by every UIKit screen.
enum Theme {
    static let gold = UIColor(red: 0.93, green: 0.80, blue: 0.36, alpha: 1)
    static let ember = UIColor(red: 0.64, green: 0.19, blue: 0.13, alpha: 1)
    static let emberDark = UIColor(red: 0.40, green: 0.11, blue: 0.08, alpha: 1)
    static let panel = UIColor(red: 0.06, green: 0.045, blue: 0.07, alpha: 0.94)
    static let card = UIColor(red: 0.13, green: 0.11, blue: 0.14, alpha: 0.96)
    static let cardLocked = UIColor(white: 0.10, alpha: 0.85)
    static let ink = UIColor(red: 0.96, green: 0.92, blue: 0.84, alpha: 1)

    /// UI scale relative to a 540-point-tall phone. iPads get bigger text and buttons.
    static func scale(for view: UIView) -> CGFloat { max(0.9, min(1.9, view.bounds.height / 540)) }

    static func button(_ title: String, primary: Bool, k: CGFloat) -> UIButton {
        let b = UIButton(type: .custom)
        style(b, title: title, primary: primary, k: k)
        return b
    }

    static func style(_ b: UIButton, title: String, primary: Bool, k: CGFloat) {
        b.setTitle(title, for: .normal)
        b.setTitleColor(primary ? UIColor.white : Theme.ink, for: .normal)
        b.setTitleColor(UIColor(white: 1, alpha: 0.35), for: .disabled)
        b.titleLabel?.font = .systemFont(ofSize: 19 * k, weight: .bold)
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.titleLabel?.minimumScaleFactor = 0.6
        b.backgroundColor = primary ? Theme.ember : Theme.card
        b.layer.cornerRadius = 12 * k
        b.layer.borderWidth = primary ? 1.5 : 1
        b.layer.borderColor = (primary ? Theme.gold : UIColor(white: 1, alpha: 0.18)).cgColor
    }

    static func label(_ size: CGFloat, _ weight: UIFont.Weight, _ color: UIColor = Theme.ink) -> UILabel {
        let l = UILabel(); l.font = .systemFont(ofSize: size, weight: weight); l.textColor = color; return l
    }

    /// Crops one 128x128 frame out of the sprite atlas (for portraits in UIKit screens).
    static func atlasImage(row: Int, frame: Int) -> UIImage? {
        guard let url = Bundle.main.url(forResource: "atlas", withExtension: "png"),
              let full = UIImage(contentsOfFile: url.path)?.cgImage else { return nil }
        let r = CGRect(x: frame * 128, y: row * 128, width: 128, height: 128)
        guard let c = full.cropping(to: r) else { return nil }
        return UIImage(cgImage: c)
    }

    /// Crops one of the 8 intro paintings (512x288) out of the atlas.
    static func introImage(_ i: Int) -> UIImage? {
        guard let url = Bundle.main.url(forResource: "atlas", withExtension: "png"),
              let full = UIImage(contentsOfFile: url.path)?.cgImage else { return nil }
        let r = CGRect(x: (i % 2) * 512, y: 2304 + (i / 2) * 288, width: 512, height: 288)
        guard let c = full.cropping(to: r) else { return nil }
        return UIImage(cgImage: c)
    }
}

/// Localized string from the C++ string tables.
func L(_ game: OpaquePointer, _ key: String) -> String { String(cString: nge_text(game, key)) }
