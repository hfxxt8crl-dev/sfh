import UIKit

/// Full settings screen: language, music / effects / narrator volume, narration on-off, vibration, battery saver, erase progress, credits.
final class SettingsView: UIView {
    var game: OpaquePointer!
    var onClose: (() -> Void)?
    var onLanguage: ((Int) -> Void)?
    var onChanged: (() -> Void)?
    var onReset: (() -> Void)?

    private let scroll = UIScrollView()
    private let titleLabel = Theme.label(30, .heavy, Theme.gold)
    private let backButton = UIButton(type: .custom)
    private let langLabel = Theme.label(16, .semibold), musicLabel = Theme.label(16, .semibold), sfxLabel = Theme.label(16, .semibold)
    private let narrLabel = Theme.label(16, .semibold), narrVolLabel = Theme.label(16, .semibold), hapLabel = Theme.label(16, .semibold), saverLabel = Theme.label(16, .semibold)
    private let noVoiceLabel = Theme.label(12, .regular, UIColor(white: 1, alpha: 0.6))
    private let creditsLabel = Theme.label(13, .regular, UIColor(white: 1, alpha: 0.6))
    private let language = UISegmentedControl(items: ["English", "العربية", "Kurdî", "中文", "Türkçe"])
    private let musicSlider = UISlider(), sfxSlider = UISlider(), narrSlider = UISlider()
    private let narrSwitch = UISwitch(), hapSwitch = UISwitch(), saverSwitch = UISwitch()
    private let resetButton = UIButton(type: .custom)
    private var resetArmed = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.05, alpha: 0.97)
        noVoiceLabel.numberOfLines = 2; creditsLabel.numberOfLines = 4; creditsLabel.textAlignment = .center
        language.addTarget(self, action: #selector(languageChanged), for: .valueChanged)
        for s in [musicSlider, sfxSlider, narrSlider] { s.minimumValue = 0; s.maximumValue = 1; s.minimumTrackTintColor = Theme.gold; s.addTarget(self, action: #selector(valuesChanged), for: .valueChanged) }
        for s in [narrSwitch, hapSwitch, saverSwitch] { s.onTintColor = Theme.ember; s.addTarget(self, action: #selector(valuesChanged), for: .valueChanged) }
        backButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)
        addSubview(scroll); addSubview(titleLabel); addSubview(backButton)
        for v in [langLabel, musicLabel, sfxLabel, narrLabel, narrVolLabel, hapLabel, saverLabel, noVoiceLabel, creditsLabel, language, musicSlider, sfxSlider, narrSlider, narrSwitch, hapSwitch, saverSwitch, resetButton] as [UIView] { scroll.addSubview(v) }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        guard game != nil else { return }
        let s = Settings.shared, k = Theme.scale(for: self)
        titleLabel.text = L(game, "ui.settings")
        Theme.style(backButton, title: "‹  " + L(game, "ui.back"), primary: false, k: k)
        langLabel.text = L(game, "ui.language"); musicLabel.text = L(game, "set.music"); sfxLabel.text = L(game, "set.sfx")
        narrLabel.text = L(game, "set.narration"); narrVolLabel.text = L(game, "set.narration_vol"); hapLabel.text = L(game, "set.haptics"); saverLabel.text = L(game, "set.saver")
        language.selectedSegmentIndex = Int(nge_language(game))
        musicSlider.value = s.musicVolume; sfxSlider.value = s.sfxVolume; narrSlider.value = s.narrationVolume
        narrSwitch.isOn = s.narrationOn; hapSwitch.isOn = s.haptics; saverSwitch.isOn = s.batterySaver
        noVoiceLabel.text = Narrator.shared.hasVoice(lang: Int(nge_language(game))) ? "" : L(game, "set.no_voice")
        creditsLabel.text = L(game, "set.credits_text")
        resetArmed = false
        Theme.style(resetButton, title: L(game, "set.reset"), primary: false, k: k)
        resetButton.setTitleColor(UIColor(red: 1, green: 0.5, blue: 0.45, alpha: 1), for: .normal)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let k = Theme.scale(for: self), W = bounds.width, H = bounds.height, ins = safeAreaInsets
        let rtl = nge_language_is_rtl(game) != 0
        titleLabel.font = .systemFont(ofSize: 30 * k, weight: .heavy)
        titleLabel.textAlignment = .center
        titleLabel.frame = CGRect(x: 0, y: 14 * k + ins.top, width: W, height: 40 * k)
        backButton.frame = CGRect(x: 16 * k + ins.left, y: 16 * k + ins.top, width: 120 * k, height: 38 * k)
        let top = titleLabel.frame.maxY + 8 * k
        scroll.frame = CGRect(x: 0, y: top, width: W, height: H - top)
        let pw = min(620 * k, W - 40), x0 = (W - pw) / 2, rowH = 50 * k
        var y: CGFloat = 8 * k
        func row(_ label: UILabel, _ control: UIView, controlW: CGFloat) {
            label.font = .systemFont(ofSize: 16 * k, weight: .semibold)
            label.textAlignment = rtl ? .right : .left
            let cw = controlW, ch: CGFloat = control is UISwitch ? 31 : 32 * k
            let lw = pw - cw - 12 * k
            if rtl { label.frame = CGRect(x: x0 + pw - lw, y: y, width: lw, height: rowH); control.frame = CGRect(x: x0, y: y + (rowH - ch) / 2, width: cw, height: ch) }
            else { label.frame = CGRect(x: x0, y: y, width: lw, height: rowH); control.frame = CGRect(x: x0 + pw - cw, y: y + (rowH - ch) / 2, width: cw, height: ch) }
            y += rowH
        }
        row(langLabel, language, controlW: min(pw * 0.62, 400 * k))
        row(musicLabel, musicSlider, controlW: pw * 0.5)
        row(sfxLabel, sfxSlider, controlW: pw * 0.5)
        row(narrLabel, narrSwitch, controlW: 51)
        row(narrVolLabel, narrSlider, controlW: pw * 0.5)
        noVoiceLabel.font = .systemFont(ofSize: 12 * k); noVoiceLabel.textAlignment = rtl ? .right : .left
        noVoiceLabel.frame = CGRect(x: x0, y: y - 6 * k, width: pw, height: 34 * k); y += 34 * k
        row(hapLabel, hapSwitch, controlW: 51)
        row(saverLabel, saverSwitch, controlW: 51)
        y += 10 * k
        resetButton.frame = CGRect(x: x0 + pw * 0.15, y: y, width: pw * 0.7, height: 46 * k); resetButton.layer.cornerRadius = 12 * k; y += 62 * k
        creditsLabel.font = .systemFont(ofSize: 13 * k); creditsLabel.frame = CGRect(x: x0, y: y, width: pw, height: 70 * k); y += 90 * k + ins.bottom
        scroll.contentSize = CGSize(width: W, height: y)
    }

    @objc private func languageChanged() {
        nge_set_language(game, Int32(language.selectedSegmentIndex))
        onLanguage?(language.selectedSegmentIndex); refresh()
    }
    @objc private func valuesChanged() {
        let s = Settings.shared
        s.musicVolume = musicSlider.value; s.sfxVolume = sfxSlider.value; s.narrationVolume = narrSlider.value
        s.narrationOn = narrSwitch.isOn; s.haptics = hapSwitch.isOn; s.batterySaver = saverSwitch.isOn
        onChanged?()
    }
    @objc private func closeTapped() { onClose?() }
    @objc private func resetTapped() {
        if resetArmed { resetArmed = false; onReset?(); refresh(); return }
        resetArmed = true
        resetButton.setTitle(L(game, "set.reset_confirm"), for: .normal)
        resetButton.backgroundColor = Theme.emberDark
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            guard let self = self, self.resetArmed else { return }
            self.resetArmed = false; self.refresh()
        }
    }
}
