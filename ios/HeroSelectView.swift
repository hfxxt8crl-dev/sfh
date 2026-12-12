import UIKit

/// Hero picker: six cards with portraits, the ability and its stats.
final class HeroSelectView: UIView {
    var game: OpaquePointer!
    var onClose: (() -> Void)?
    var onChanged: (() -> Void)?

    private let titleLabel = Theme.label(28, .heavy, Theme.gold)
    private let backButton = UIButton(type: .custom)
    private var cards: [UIButton] = []
    private var portraits: [UIImageView] = []
    private var nameLabels: [UILabel] = []
    private let abilityTitle = Theme.label(20, .bold, Theme.gold)
    private let abilityText = Theme.label(15, .regular)
    private let statsLabel = Theme.label(14, .semibold, UIColor(white: 1, alpha: 0.85))
    private var selected = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.05, alpha: 0.97)
        abilityText.numberOfLines = 3; statsLabel.numberOfLines = 2
        backButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        addSubview(titleLabel); addSubview(backButton); addSubview(abilityTitle); addSubview(abilityText); addSubview(statsLabel)
        for i in 0..<6 {
            let b = UIButton(type: .custom); b.tag = i
            b.backgroundColor = Theme.card; b.layer.cornerRadius = 14; b.layer.borderWidth = 2; b.layer.borderColor = UIColor(white: 1, alpha: 0.12).cgColor
            b.addTarget(self, action: #selector(cardTapped(_:)), for: .touchUpInside)
            let iv = UIImageView(image: Theme.atlasImage(row: 10 + i, frame: 0)); iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
            let nl = Theme.label(16, .bold); nl.textAlignment = .center; nl.adjustsFontSizeToFitWidth = true; nl.minimumScaleFactor = 0.6; nl.isUserInteractionEnabled = false
            b.addSubview(iv); b.addSubview(nl); addSubview(b)
            cards.append(b); portraits.append(iv); nameLabels.append(nl)
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        guard game != nil else { return }
        let k = Theme.scale(for: self)
        selected = Int(nge_selected_hero(game))
        titleLabel.text = L(game, "ui.choose_hero")
        Theme.style(backButton, title: "‹  " + L(game, "ui.back"), primary: false, k: k)
        for i in 0..<6 { nameLabels[i].text = L(game, "hero.\(i)") }
        updateDetail()
        setNeedsLayout()
    }

    private func updateDetail() {
        let id = Int32(selected)
        for (i, b) in cards.enumerated() {
            b.layer.borderColor = (i == selected ? Theme.gold : UIColor(white: 1, alpha: 0.12)).cgColor
            b.backgroundColor = i == selected ? UIColor(red: 0.22, green: 0.15, blue: 0.10, alpha: 0.98) : Theme.card
        }
        abilityTitle.text = "\(L(game, "hero.\(selected)")) · \(L(game, "ability.\(selected)"))"
        abilityText.text = L(game, "abil.d.\(selected)")
        statsLabel.text = "\(L(game, "stat.hp")) \(nge_hero_info(id, 0))    \(L(game, "stat.dmg")) \(nge_hero_info(id, 1))    \(L(game, "stat.range")) \(Double(nge_hero_info(id, 2)) / 10)    \(L(game, "stat.speed")) \(Double(nge_hero_info(id, 3)) / 10)    \(L(game, "stat.cd")) \(nge_hero_info(id, 4))s"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let k = Theme.scale(for: self), W = bounds.width, H = bounds.height, ins = safeAreaInsets
        titleLabel.font = .systemFont(ofSize: 28 * k, weight: .heavy); titleLabel.textAlignment = .center
        titleLabel.frame = CGRect(x: 0, y: 14 * k + ins.top, width: W, height: 38 * k)
        backButton.frame = CGRect(x: 16 * k + ins.left, y: 16 * k + ins.top, width: 120 * k, height: 38 * k)
        let m = 24 * k + max(ins.left, ins.right), gap = 12 * k
        let cw = (W - 2 * m - 5 * gap) / 6, ch = min(cw * 1.35, H * 0.42), y = titleLabel.frame.maxY + 18 * k
        for (i, b) in cards.enumerated() {
            b.frame = CGRect(x: m + CGFloat(i) * (cw + gap), y: y, width: cw, height: ch)
            b.layer.cornerRadius = 14 * k
            portraits[i].frame = CGRect(x: 4, y: 4, width: cw - 8, height: ch - 34 * k)
            nameLabels[i].font = .systemFont(ofSize: 16 * k, weight: .bold)
            nameLabels[i].frame = CGRect(x: 4, y: ch - 32 * k, width: cw - 8, height: 28 * k)
        }
        let dy = y + ch + 22 * k
        abilityTitle.font = .systemFont(ofSize: 21 * k, weight: .bold); abilityText.font = .systemFont(ofSize: 16 * k); statsLabel.font = .systemFont(ofSize: 14 * k, weight: .semibold)
        let rtl = nge_language_is_rtl(game) != 0
        for l in [abilityTitle, abilityText, statsLabel] { l.textAlignment = rtl ? .right : .left }
        abilityTitle.frame = CGRect(x: m, y: dy, width: W - 2 * m, height: 28 * k)
        abilityText.frame = CGRect(x: m, y: dy + 32 * k, width: W - 2 * m, height: 66 * k)
        statsLabel.frame = CGRect(x: m, y: dy + 104 * k, width: W - 2 * m, height: 40 * k)
    }

    @objc private func cardTapped(_ b: UIButton) {
        selected = b.tag
        nge_set_hero(game, Int32(selected))
        Haptics.tap(); updateDetail(); onChanged?()
    }
    @objc private func closeTapped() { onClose?() }
}
