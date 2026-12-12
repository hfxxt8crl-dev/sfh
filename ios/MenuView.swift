import UIKit

/// Level select: chapter pager, 15 battle cards (or the chapter's side missions), hero and difficulty.
final class MenuView: UIView {
    var game: OpaquePointer!
    var onStart: ((Int) -> Void)?
    var onSurvival: (() -> Void)?
    var onBack: (() -> Void)?
    var onHero: (() -> Void)?

    private var chapter = 0
    private var showSide = false
    private let backButton = UIButton(type: .custom)
    private let titleLabel = Theme.label(30, .heavy)
    private let briefLabel = Theme.label(15, .regular, UIColor(white: 1, alpha: 0.82))
    private let prevButton = UIButton(type: .custom), nextButton = UIButton(type: .custom), modeButton = UIButton(type: .custom)
    private var levelButtons: [UIButton] = []
    private let heroButton = UIButton(type: .custom)
    private let heroImage = UIImageView()
    private let heroName = Theme.label(15, .bold)
    private let diffLabel = Theme.label(13, .semibold, Theme.gold)
    private let diff = UISegmentedControl(items: ["", "", ""])
    private let survivalButton = UIButton(type: .custom)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.42)
        briefLabel.numberOfLines = 3
        for b in [prevButton, nextButton, modeButton, backButton, survivalButton, heroButton] { b.isExclusiveTouch = true }
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        prevButton.addTarget(self, action: #selector(prevTapped), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(nextTapped), for: .touchUpInside)
        modeButton.addTarget(self, action: #selector(modeTapped), for: .touchUpInside)
        survivalButton.addTarget(self, action: #selector(survivalTapped), for: .touchUpInside)
        heroButton.addTarget(self, action: #selector(heroTapped), for: .touchUpInside)
        diff.selectedSegmentIndex = 1
        diff.addTarget(self, action: #selector(diffChanged), for: .valueChanged)
        heroImage.contentMode = .scaleAspectFit; heroImage.isUserInteractionEnabled = false; heroName.isUserInteractionEnabled = false
        heroButton.addSubview(heroImage); heroButton.addSubview(heroName)
        for v in [titleLabel, briefLabel, backButton, prevButton, nextButton, modeButton, diffLabel, diff, survivalButton, heroButton] as [UIView] { addSubview(v) }
        for i in 0..<15 {
            let b = UIButton(type: .custom); b.tag = i
            b.titleLabel?.numberOfLines = 2; b.titleLabel?.textAlignment = .center
            b.addTarget(self, action: #selector(levelTapped(_:)), for: .touchUpInside); addSubview(b); levelButtons.append(b)
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func levelIds() -> [Int] {
        if !showSide { return (0..<15).map { chapter * 15 + $0 } }
        let total = Int(nge_level_count())
        return (105..<total).filter { Int(nge_level_chapter(Int32($0))) == chapter }
    }

    func refresh(startChapterFromProgress: Bool = false) {
        guard game != nil else { return }
        let k = Theme.scale(for: self)
        if startChapterFromProgress { chapter = min(6, Int(nge_next_level(game)) / 15); showSide = false }
        titleLabel.text = "\(chapter + 1). \(L(game, "ch.\(chapter)"))"
        briefLabel.text = L(game, "brief.\(chapter)")
        Theme.style(backButton, title: "‹  " + L(game, "ui.back"), primary: false, k: k)
        Theme.style(prevButton, title: "‹", primary: false, k: k); Theme.style(nextButton, title: "›", primary: false, k: k)
        Theme.style(modeButton, title: showSide ? L(game, "ui.campaign") : L(game, "ui.side"), primary: false, k: k)
        diffLabel.text = L(game, "ui.difficulty")
        for (i, key) in ["ui.easy", "ui.normal", "ui.hard"].enumerated() { diff.setTitle(L(game, key), forSegmentAt: i) }
        let unlockedSurvival = nge_survival_unlocked(game) != 0
        Theme.style(survivalButton, title: (unlockedSurvival ? "" : "🔒 ") + L(game, "ui.survival"), primary: false, k: k)
        survivalButton.isEnabled = unlockedSurvival
        let hero = Int(nge_selected_hero(game))
        heroImage.image = Theme.atlasImage(row: 10 + hero, frame: 0); heroName.text = L(game, "hero.\(hero)")
        heroButton.backgroundColor = Theme.card; heroButton.layer.borderWidth = 1.5; heroButton.layer.borderColor = Theme.gold.cgColor
        let nextLevel = Int(nge_next_level(game)), ids = levelIds()
        let icons = ["⚔️", "⏳", "🛡️", "🗡️", "🏰"]
        for (i, b) in levelButtons.enumerated() {
            guard i < ids.count else { b.isHidden = true; continue }
            let id = ids[i], id32 = Int32(id)
            b.isHidden = false; b.tag = id
            let unlocked = nge_level_unlocked(game, id32) != 0, won = nge_level_won(game, id32) != 0, boss = nge_level_is_boss(id32) != 0
            let number = showSide ? i + 1 : id % 15 + 1
            let obj = Int(nge_level_objective(id32))
            var top = "\(number)"
            if boss { top += " ★" }
            let icon = obj >= 0 && obj < icons.count ? icons[obj] : ""
            b.setTitle(unlocked ? "\(top)\n\(won ? "✓" : icon)" : "🔒", for: .normal)
            b.isEnabled = unlocked
            b.setTitleColor(.white, for: .normal); b.setTitleColor(UIColor(white: 1, alpha: 0.4), for: .disabled)
            b.backgroundColor = won ? UIColor(red: 0.16, green: 0.33, blue: 0.20, alpha: 0.96) : unlocked ? Theme.ember : Theme.cardLocked
            let isNext = !showSide && id == nextLevel
            b.layer.borderWidth = isNext ? 3 : 1; b.layer.borderColor = (isNext ? Theme.gold : UIColor(white: 1, alpha: 0.15)).cgColor
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard game != nil else { return }
        let k = Theme.scale(for: self), W = bounds.width, H = bounds.height, ins = safeAreaInsets
        let rtl = nge_language_is_rtl(game) != 0
        semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        let m = 22 * k + max(ins.left, ins.right)
        let topY = 12 * k + ins.top
        backButton.frame = CGRect(x: m, y: topY, width: 110 * k, height: 40 * k)
        titleLabel.font = .systemFont(ofSize: 30 * k, weight: .heavy); titleLabel.textAlignment = .center
        titleLabel.frame = CGRect(x: m + 120 * k, y: topY, width: W - 2 * m - 240 * k - 130 * k, height: 40 * k)
        let ctrlW = 130 * k
        modeButton.frame = CGRect(x: W - m - ctrlW, y: topY, width: ctrlW, height: 40 * k)
        prevButton.frame = CGRect(x: W - m - ctrlW - 12 * k - 100 * k, y: topY, width: 44 * k, height: 40 * k)
        nextButton.frame = CGRect(x: W - m - ctrlW - 12 * k - 50 * k, y: topY, width: 44 * k, height: 40 * k)
        briefLabel.font = .systemFont(ofSize: 15 * k); briefLabel.textAlignment = rtl ? .right : .left
        briefLabel.frame = CGRect(x: m, y: topY + 48 * k, width: W - 2 * m, height: 50 * k)
        let bottomH = 84 * k, gridTop = topY + 104 * k, gridBottom = H - bottomH - 16 * k - ins.bottom
        let cols = 5, gap = 10 * k, gw = W - 2 * m
        let bw = (gw - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let rows = 3, bh = min(bw * 0.8, (gridBottom - gridTop - gap * CGFloat(rows - 1)) / CGFloat(rows))
        var n = 0
        for b in levelButtons where !b.isHidden {
            let r = n / cols, c = n % cols
            b.frame = CGRect(x: m + CGFloat(c) * (bw + gap), y: gridTop + CGFloat(r) * (bh + gap), width: bw, height: bh)
            b.layer.cornerRadius = 12 * k; b.titleLabel?.font = .systemFont(ofSize: 20 * k, weight: .bold); n += 1
        }
        let y = H - bottomH - 10 * k - ins.bottom
        heroButton.frame = CGRect(x: m, y: y, width: 230 * k, height: bottomH); heroButton.layer.cornerRadius = 14 * k
        heroImage.frame = CGRect(x: 6 * k, y: 4 * k, width: bottomH - 8 * k, height: bottomH - 8 * k)
        heroName.font = .systemFont(ofSize: 16 * k, weight: .bold); heroName.textAlignment = .center
        heroName.frame = CGRect(x: bottomH, y: bottomH / 2 - 11 * k, width: 230 * k - bottomH - 6 * k, height: 22 * k)
        diffLabel.font = .systemFont(ofSize: 13 * k, weight: .semibold); diffLabel.textAlignment = .center
        let dx = m + 230 * k + 20 * k, dw = min(340 * k, W - dx - m - 190 * k)
        diffLabel.frame = CGRect(x: dx, y: y + 6 * k, width: dw, height: 18 * k)
        diff.frame = CGRect(x: dx, y: y + 30 * k, width: dw, height: 38 * k)
        survivalButton.frame = CGRect(x: W - m - 170 * k, y: y + 20 * k, width: 170 * k, height: 48 * k); survivalButton.layer.cornerRadius = 12 * k
        survivalButton.titleLabel?.font = .systemFont(ofSize: 18 * k, weight: .bold)
    }

    @objc private func backTapped() { Haptics.tap(); onBack?() }
    @objc private func prevTapped() { chapter = max(0, chapter - 1); Haptics.tap(); refresh() }
    @objc private func nextTapped() { chapter = min(6, chapter + 1); Haptics.tap(); refresh() }
    @objc private func modeTapped() { showSide.toggle(); Haptics.tap(); refresh() }
    @objc private func levelTapped(_ b: UIButton) { Haptics.tap(); onStart?(b.tag) }
    @objc private func survivalTapped() { Haptics.tap(); onSurvival?() }
    @objc private func heroTapped() { Haptics.tap(); onHero?() }
    @objc private func diffChanged() { nge_set_difficulty(game, Int32(diff.selectedSegmentIndex)) }
}
