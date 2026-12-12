import UIKit

/// Chapter epilogue + decision panel, and the ending screen. All text comes from the C++ string tables.
final class StoryView: UIView {
    private let titleLabel = UILabel(), bodyLabel = UILabel(), promptLabel = UILabel()
    private var optionButtons: [UIButton] = []
    private let continueButton = UIButton(type: .system)
    private var onChoose: ((Int) -> Void)?
    private var onClose: (() -> Void)?
    private var rtl = false
    var narrate: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.78)
        titleLabel.font = .systemFont(ofSize: 30, weight: .heavy); titleLabel.textColor = UIColor(red: 0.91, green: 0.85, blue: 0.38, alpha: 1); titleLabel.textAlignment = .center
        bodyLabel.font = .systemFont(ofSize: 17); bodyLabel.textColor = .white; bodyLabel.numberOfLines = 0; bodyLabel.textAlignment = .center
        promptLabel.font = .systemFont(ofSize: 19, weight: .semibold); promptLabel.textColor = .white; promptLabel.numberOfLines = 0; promptLabel.textAlignment = .center
        continueButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold); continueButton.setTitleColor(.white, for: .normal)
        continueButton.backgroundColor = UIColor(red: 0.55, green: 0.2, blue: 0.15, alpha: 0.95); continueButton.layer.cornerRadius = 10
        continueButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        for _ in 0..<3 {
            let b = UIButton(type: .system); b.titleLabel?.numberOfLines = 2; b.titleLabel?.textAlignment = .center; b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            b.setTitleColor(.white, for: .normal); b.backgroundColor = UIColor(white: 0.18, alpha: 0.95); b.layer.cornerRadius = 10
            b.addTarget(self, action: #selector(optionTapped(_:)), for: .touchUpInside); optionButtons.append(b)
        }
        for v in [titleLabel, bodyLabel, promptLabel, continueButton] as [UIView] { addSubview(v) }
        optionButtons.forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Epilogue, then (if `options` is given) the decision. Passing no options shows a plain page with a continue button (used for endings).
    func show(title: String, body: String, prompt: String?, options: [String]?, continueTitle: String, rtl: Bool,
              onChoose: ((Int) -> Void)?, onClose: @escaping () -> Void) {
        self.onChoose = onChoose; self.onClose = onClose; self.rtl = rtl
        titleLabel.text = title; bodyLabel.text = body; promptLabel.text = prompt; promptLabel.isHidden = prompt == nil
        continueButton.setTitle(continueTitle, for: .normal)
        for (i, b) in optionButtons.enumerated() {
            if let o = options, i < o.count { b.setTitle(o[i], for: .normal); b.isHidden = false } else { b.isHidden = true }
        }
        continueButton.isHidden = options != nil
        semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        isHidden = false; setNeedsLayout()
        narrate?([body, prompt ?? ""].filter { !$0.isEmpty }.joined(separator: ". "))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, H = bounds.height, m: CGFloat = 40, k = Theme.scale(for: self)
        titleLabel.font = .systemFont(ofSize: 30 * k, weight: .heavy); bodyLabel.font = .systemFont(ofSize: 17 * k); promptLabel.font = .systemFont(ofSize: 19 * k, weight: .semibold)
        optionButtons.forEach { $0.titleLabel?.font = .systemFont(ofSize: 15 * k, weight: .semibold) }
        titleLabel.frame = CGRect(x: m, y: H * 0.08, width: W - 2 * m, height: 38)
        bodyLabel.frame = CGRect(x: m, y: H * 0.08 + 46, width: W - 2 * m, height: 70)
        var y = H * 0.08 + 130
        if !promptLabel.isHidden { promptLabel.frame = CGRect(x: m, y: y, width: W - 2 * m, height: 52); y += 62 }
        let visible = optionButtons.filter { !$0.isHidden }
        for b in visible { b.frame = CGRect(x: m + 40, y: y, width: W - 2 * (m + 40), height: 52); y += 62 }
        continueButton.frame = CGRect(x: (W - 220) / 2, y: max(y + 10, H * 0.72), width: 220, height: 48)
    }

    @objc private func optionTapped(_ b: UIButton) {
        guard let i = optionButtons.firstIndex(of: b) else { return }
        isHidden = true; onChoose?(i + 1)
    }
    @objc private func closeTapped() { isHidden = true; onClose?() }
}
