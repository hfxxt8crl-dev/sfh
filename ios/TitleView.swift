import UIKit

/// Title screen drawn over the Metal backdrop: logo, Play / Survival / Settings.
final class TitleView: UIView {
    var game: OpaquePointer!
    var onPlay: (() -> Void)?
    var onSurvival: (() -> Void)?
    var onSettings: (() -> Void)?

    private let titleLabel = Theme.label(56, .heavy, Theme.gold)
    private let subtitleLabel = Theme.label(14, .semibold, UIColor(white: 1, alpha: 0.7))
    private let playButton = UIButton(type: .custom)
    private let survivalButton = UIButton(type: .custom)
    private let settingsButton = UIButton(type: .custom)
    private let bestLabel = Theme.label(13, .semibold, Theme.gold)

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.5
        titleLabel.shadowColor = UIColor(white: 0, alpha: 0.8)
        titleLabel.shadowOffset = CGSize(width: 0, height: 3)
        subtitleLabel.textAlignment = .center
        bestLabel.textAlignment = .center
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        survivalButton.addTarget(self, action: #selector(survivalTapped), for: .touchUpInside)
        settingsButton.addTarget(self, action: #selector(settingsTapped), for: .touchUpInside)
        for v in [titleLabel, subtitleLabel, playButton, survivalButton, settingsButton, bestLabel] as [UIView] { addSubview(v) }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        guard game != nil else { return }
        let k = Theme.scale(for: self)
        titleLabel.text = L(game, "title")
        subtitleLabel.text = "NIKA Global Innovations"
        Theme.style(playButton, title: L(game, "ui.play"), primary: true, k: k)
        let unlocked = nge_survival_unlocked(game) != 0
        Theme.style(survivalButton, title: (unlocked ? "" : "🔒 ") + L(game, "ui.survival"), primary: false, k: k)
        survivalButton.isEnabled = unlocked
        Theme.style(settingsButton, title: L(game, "ui.settings"), primary: false, k: k)
        var st = NGEState(); nge_state(game, &st)
        bestLabel.text = st.bestWave > 0 ? "\(L(game, "ui.best_wave")): \(st.bestWave)" : ""
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let k = Theme.scale(for: self), W = bounds.width, H = bounds.height
        titleLabel.font = .systemFont(ofSize: 58 * k, weight: .heavy)
        subtitleLabel.font = .systemFont(ofSize: 14 * k, weight: .semibold)
        bestLabel.font = .systemFont(ofSize: 13 * k, weight: .semibold)
        titleLabel.frame = CGRect(x: W * 0.05, y: H * 0.09, width: W * 0.9, height: 72 * k)
        subtitleLabel.frame = CGRect(x: 0, y: titleLabel.frame.maxY + 2, width: W, height: 20 * k)
        let bw = min(230 * k, (W - 80) / 3), bh = 54 * k, gap = 16 * k, total = bw * 3 + gap * 2
        let y = H - bh - 40 * k - safeAreaInsets.bottom
        let x0 = (W - total) / 2
        playButton.frame = CGRect(x: x0, y: y, width: bw, height: bh)
        survivalButton.frame = CGRect(x: x0 + bw + gap, y: y, width: bw, height: bh)
        settingsButton.frame = CGRect(x: x0 + 2 * (bw + gap), y: y, width: bw, height: bh)
        bestLabel.frame = CGRect(x: x0 + bw + gap, y: y + bh + 4, width: bw, height: 16 * k)
        for b in [playButton, survivalButton, settingsButton] { b.layer.cornerRadius = 12 * k; b.titleLabel?.font = .systemFont(ofSize: 20 * k, weight: .bold) }
    }

    @objc private func playTapped() { onPlay?() }
    @objc private func survivalTapped() { onSurvival?() }
    @objc private func settingsTapped() { onSettings?() }
}
