import UIKit

/// Full-screen story card shown before the first battle of a chapter: a painting, the title and the narrated briefing.
final class ChapterCardView: UIView {
    var game: OpaquePointer!
    var onBegin: (() -> Void)?
    var narrate: ((String) -> Void)?

    private let image = UIImageView()
    private let shade = CAGradientLayer()
    private let numberLabel = Theme.label(16, .bold, Theme.gold)
    private let titleLabel = Theme.label(40, .heavy)
    private let briefLabel = Theme.label(19, .regular)
    private let beginButton = UIButton(type: .custom)
    private var chapter = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        image.contentMode = .scaleAspectFill; image.clipsToBounds = true
        shade.colors = [UIColor(white: 0, alpha: 0.15).cgColor, UIColor(white: 0, alpha: 0.88).cgColor]; shade.startPoint = CGPoint(x: 0.5, y: 0.2); shade.endPoint = CGPoint(x: 0.5, y: 1)
        briefLabel.numberOfLines = 4
        beginButton.addTarget(self, action: #selector(beginTapped), for: .touchUpInside)
        addSubview(image); layer.addSublayer(shade)
        for v in [numberLabel, titleLabel, briefLabel, beginButton] as [UIView] { addSubview(v) }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(chapter c: Int) {
        chapter = c
        let art = [6, 0, 5, 3, 4, 2, 7][max(0, min(6, c))]                      // which opening painting illustrates which chapter
        image.image = Theme.introImage(art)
        numberLabel.text = "\(c + 1) / 7"
        titleLabel.text = L(game, "ch.\(c)")
        briefLabel.text = L(game, "brief.\(c)")
        Theme.style(beginButton, title: L(game, "chapter.begin"), primary: true, k: Theme.scale(for: self))
        isHidden = false; setNeedsLayout()
        narrate?("\(L(game, "ch.\(c)")). \(L(game, "brief.\(c)"))")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let k = Theme.scale(for: self), W = bounds.width, H = bounds.height, ins = safeAreaInsets
        let rtl = game != nil && nge_language_is_rtl(game) != 0
        image.frame = bounds; shade.frame = bounds
        let m = 40 * k + max(ins.left, ins.right), al: NSTextAlignment = rtl ? .right : .left
        numberLabel.font = .systemFont(ofSize: 16 * k, weight: .bold); titleLabel.font = .systemFont(ofSize: 44 * k, weight: .heavy); briefLabel.font = .systemFont(ofSize: 19 * k)
        for l in [numberLabel, titleLabel, briefLabel] { l.textAlignment = al }
        let bh = 52 * k, by = H - bh - 28 * k - ins.bottom
        beginButton.frame = CGRect(x: rtl ? m : W - m - 200 * k, y: by, width: 200 * k, height: bh)
        briefLabel.frame = CGRect(x: m, y: by - 118 * k, width: W - 2 * m, height: 110 * k)
        titleLabel.frame = CGRect(x: m, y: briefLabel.frame.minY - 54 * k, width: W - 2 * m, height: 50 * k)
        numberLabel.frame = CGRect(x: m, y: titleLabel.frame.minY - 24 * k, width: W - 2 * m, height: 20 * k)
    }

    @objc private func beginTapped() { isHidden = true; Haptics.tap(); onBegin?() }
}
