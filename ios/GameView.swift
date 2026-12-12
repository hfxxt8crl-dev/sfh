import MetalKit
import UIKit

/// The game's root view: owns the C++ game core, the Metal renderer, audio, narration and every UIKit screen.
final class GameView: MTKView, MTKViewDelegate, UIGestureRecognizerDelegate {
    // core
    private var game: OpaquePointer
    private var renderer: Renderer?
    private var camera = Camera()
    private let vfx = VFX()
    private let audio = AudioEngine()
    private let narrator = Narrator.shared
    private let settings = Settings.shared
    private let costs: [Int32]
    private var last = CACurrentMediaTime()
    private var vscale: CGFloat = 1                 // points -> virtual units (the world is always 540 virtual units tall)
    private var unitBuffer = [NGEUnit](repeating: NGEUnit(), count: 320)
    private var eventBuffer = [NGEEvent](repeating: NGEEvent(), count: 96)
    private var centered = false
    private var lastPhase: Int32 = -1
    private var lastSubtitle = ""
    private var touching = false
    private var lastFpsCheck: CFTimeInterval = 0
    private var nextThunder: CFTimeInterval = 0
    private var pendingLevel = 0
    private enum MenuScreen { case title, levels }
    private var menuScreen: MenuScreen = .title
    private var chapterForArt = 0

    // screens
    private let titleView = TitleView(), levelMenu = MenuView(), settingsView = SettingsView(), heroSelect = HeroSelectView(), chapterCard = ChapterCardView(), story = StoryView()

    // HUD / overlay labels
    private let goldLabel = UILabel(), subtitleLabel = UILabel(), hintLabel = UILabel(), bannerLabel = UILabel(), heroLabel = UILabel()
    private let objectiveLabel = UILabel(), tutorialLabel = UILabel(), skipLabel = UILabel(), titleLabel = UILabel()
    private var buttonLabels: [UILabel] = []
    private let pauseButton = UIButton(type: .custom)
    private let pauseView = UIView(), pauseTitle = UILabel()
    private let resumeButton = UIButton(type: .custom), pauseSettingsButton = UIButton(type: .custom), quitButton = UIButton(type: .custom)

    override init(frame: CGRect, device: MTLDevice? = nil) {
        game = nge_create()!
        costs = (0..<5).map { nge_unit_cost(Int32($0)) }
        super.init(frame: frame, device: device ?? MTLCreateSystemDefaultDevice())
        setup()
    }
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }
    deinit { nge_destroy(game) }

    // MARK: - Setup

    private func setup() {
        delegate = self
        preferredFramesPerSecond = 30
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        isMultipleTouchEnabled = true
        renderer = Renderer(view: self)
        nge_set_language(game, Self.systemLanguage())          // default; a saved language (loaded next) overrides it
        SaveStore.load(into: game)

        addGestureRecognizer({ let g = UIPanGestureRecognizer(target: self, action: #selector(onPan(_:))); g.delegate = self; return g }())
        addGestureRecognizer({ let g = UIPinchGestureRecognizer(target: self, action: #selector(onPinch(_:))); g.delegate = self; return g }())
        addGestureRecognizer({ let g = UITapGestureRecognizer(target: self, action: #selector(onTap(_:))); g.delegate = self; return g }())
        addGestureRecognizer({ let g = UILongPressGestureRecognizer(target: self, action: #selector(onHold(_:))); g.minimumPressDuration = 0.6; g.delegate = self; return g }())

        for l in [goldLabel, subtitleLabel, hintLabel, bannerLabel, heroLabel, objectiveLabel, tutorialLabel, skipLabel, titleLabel] { l.isUserInteractionEnabled = false; addSubview(l) }
        goldLabel.textColor = Theme.gold
        subtitleLabel.textColor = .white; subtitleLabel.numberOfLines = 0; subtitleLabel.textAlignment = .center
        subtitleLabel.shadowColor = .black; subtitleLabel.shadowOffset = CGSize(width: 0, height: 2)
        hintLabel.textColor = UIColor(white: 1, alpha: 0.7); hintLabel.textAlignment = .center
        skipLabel.textColor = UIColor(white: 1, alpha: 0.55); skipLabel.textAlignment = .right
        bannerLabel.textColor = .white; bannerLabel.textAlignment = .center; bannerLabel.shadowColor = .black; bannerLabel.shadowOffset = CGSize(width: 0, height: 3)
        heroLabel.textColor = Theme.gold; heroLabel.textAlignment = .center; heroLabel.adjustsFontSizeToFitWidth = true; heroLabel.minimumScaleFactor = 0.6
        objectiveLabel.textColor = .white; objectiveLabel.textAlignment = .center; objectiveLabel.shadowColor = .black; objectiveLabel.shadowOffset = CGSize(width: 0, height: 1)
        tutorialLabel.textColor = .white; tutorialLabel.textAlignment = .center; tutorialLabel.numberOfLines = 2
        tutorialLabel.backgroundColor = UIColor(white: 0, alpha: 0.6); tutorialLabel.layer.masksToBounds = true
        titleLabel.textColor = UIColor(red: 0.96, green: 0.9, blue: 0.7, alpha: 1); titleLabel.textAlignment = .center
        titleLabel.shadowColor = .black; titleLabel.shadowOffset = CGSize(width: 0, height: 3); titleLabel.adjustsFontSizeToFitWidth = true; titleLabel.minimumScaleFactor = 0.5
        for _ in 0..<5 {
            let l = UILabel(); l.textColor = .white; l.textAlignment = .center; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.55
            l.isUserInteractionEnabled = false; addSubview(l); buttonLabels.append(l)
        }
        pauseButton.setTitle("⏸", for: .normal); pauseButton.setTitleColor(.white, for: .normal)
        pauseButton.backgroundColor = UIColor(white: 0, alpha: 0.5); pauseButton.addTarget(self, action: #selector(pauseTapped), for: .touchUpInside); addSubview(pauseButton)
        pauseView.backgroundColor = UIColor(white: 0, alpha: 0.74); pauseView.isHidden = true
        pauseTitle.textColor = .white; pauseTitle.textAlignment = .center
        resumeButton.addTarget(self, action: #selector(resumeTapped), for: .touchUpInside)
        pauseSettingsButton.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        quitButton.addTarget(self, action: #selector(quitTapped), for: .touchUpInside)
        for v in [pauseTitle, resumeButton, pauseSettingsButton, quitButton] as [UIView] { pauseView.addSubview(v) }

        for v in [titleView, levelMenu, pauseView, heroSelect, settingsView, chapterCard, story] as [UIView] { v.isHidden = true; addSubview(v) }
        titleView.game = game; levelMenu.game = game; settingsView.game = game; heroSelect.game = game; chapterCard.game = game
        wireScreens()

        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.isPaused = true; nge_set_paused(self.game, 1); self.narrator.stop(); SaveStore.save(from: self.game)
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isPaused = false; self?.last = CACurrentMediaTime()
        }
        narrator.onSpeakingChanged = { [weak self] speaking in self?.audio.setDucked(speaking) }
        story.narrate = { [weak self] text in self?.speak(text) }
        chapterCard.narrate = { [weak self] text in self?.speak(text) }
    }

    private func wireScreens() {
        titleView.onPlay = { [weak self] in
            guard let self = self else { return }
            self.audio.ui("ui_confirm"); self.menuScreen = .levels; self.levelMenu.refresh(startChapterFromProgress: true)
        }
        titleView.onSurvival = { [weak self] in
            guard let self = self else { return }
            if nge_start_survival(self.game) != 0 { self.centered = false; self.audio.ui("ui_confirm") }
        }
        titleView.onSettings = { [weak self] in self?.openSettings() }
        levelMenu.onBack = { [weak self] in
            guard let self = self else { return }
            self.audio.ui("ui_back"); self.menuScreen = .title; self.titleView.refresh()
        }
        levelMenu.onHero = { [weak self] in
            guard let self = self else { return }
            self.audio.ui("ui_tap"); self.heroSelect.refresh(); self.heroSelect.isHidden = false
        }
        levelMenu.onSurvival = { [weak self] in
            guard let self = self else { return }
            if nge_start_survival(self.game) != 0 { self.centered = false; self.audio.ui("ui_confirm") }
        }
        levelMenu.onStart = { [weak self] id in
            guard let self = self else { return }
            let firstOfChapter = id < 105 && id % 15 == 0 && nge_level_won(self.game, Int32(id)) == 0
            self.pendingLevel = id
            if firstOfChapter { self.chapterCard.show(chapter: id / 15); self.audio.ui("ui_confirm") } else { self.startLevel(id) }
        }
        chapterCard.onBegin = { [weak self] in
            guard let self = self else { return }
            self.startLevel(self.pendingLevel)
        }
        heroSelect.onClose = { [weak self] in
            guard let self = self else { return }
            self.audio.ui("ui_back"); self.heroSelect.isHidden = true; self.levelMenu.refresh(); SaveStore.save(from: self.game)
        }
        heroSelect.onChanged = { [weak self] in self?.audio.ui("ui_tap") }
        settingsView.onClose = { [weak self] in
            guard let self = self else { return }
            self.audio.ui("ui_back"); self.settingsView.isHidden = true; SaveStore.save(from: self.game); self.refreshScreens()
        }
        settingsView.onChanged = { [weak self] in self?.audio.refreshVolumes() }
        settingsView.onLanguage = { [weak self] _ in self?.audio.ui("ui_tap"); self?.refreshScreens() }
        settingsView.onReset = { [weak self] in
            guard let self = self else { return }
            nge_reset_progress(self.game); SaveStore.save(from: self.game); self.refreshScreens(); self.audio.ui("ui_confirm"); Haptics.thud()
        }
    }

    private func refreshScreens() { titleView.refresh(); levelMenu.refresh(startChapterFromProgress: false); heroSelect.refresh() }
    private func startLevel(_ id: Int) {
        if nge_start_level(game, Int32(id)) != 0 { centered = false; narrator.stop(); audio.ui("ui_confirm"); Haptics.tap() }
    }
    private func speak(_ text: String) { narrator.speak(text, lang: Int(nge_language(game))) }

    private static func systemLanguage() -> Int32 {
        let code = Locale.preferredLanguages.first.flatMap { $0.split(separator: "-").first }.map(String.init)      // Locale.Language needs iOS 16
        switch code {
        case "ar": return Int32(NGE_LANG_AR)
        case "ku", "ckb", "kmr": return Int32(NGE_LANG_KMR)
        case "zh": return Int32(NGE_LANG_ZH)
        case "tr": return Int32(NGE_LANG_TR)
        default:   return Int32(NGE_LANG_EN)
        }
    }

    // MARK: - Input

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.view === self            // overlays (menus, sliders, buttons) keep their own touches; only the bare Metal view drives the camera / HUD
    }

    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        touching = g.state == .began || g.state == .changed
        let t = g.translation(in: self); camera.pan(pixels: Float(t.x / vscale)); g.setTranslation(.zero, in: self)
    }
    @objc private func onPinch(_ g: UIPinchGestureRecognizer) {
        touching = g.state == .began || g.state == .changed
        camera.applyZoom(by: Float(g.scale), aroundScreenX: Float(g.location(in: self).x / vscale)); g.scale = 1
    }
    @objc private func onTap(_ g: UITapGestureRecognizer) {
        var s = NGEState(); nge_state(game, &s)
        if !story.isHidden || !chapterCard.isHidden { return }
        if s.phase == Int32(NGE_PHASE_OVER) {
            if s.winner == 0 && s.objective != 5 { showAfterVictory(level: Int(s.level)) }
            else if s.objective == 5 { audio.ui("ui_back"); nge_open_menu(game) }
            else { audio.ui("ui_confirm"); nge_restart(game); centered = false }
            return
        }
        guard s.phase == Int32(NGE_PHASE_PLAY), nge_is_paused(game) == 0 else { return }
        let p = g.location(in: self), vx = Float(p.x / vscale), vy = Float(p.y / vscale)
        if s.heroAlive != 0, Hud.hero(viewW: camera.viewW, viewH: camera.viewH).contains(vx, vy) {
            if nge_cast(game) != 0 { Haptics.thud() } else { audio.ui("ui_error"); Haptics.failure() }
            return
        }
        for i in 0..<Hud.buttons where Hud.button(i, viewW: camera.viewW, viewH: camera.viewH).contains(vx, vy) {
            if nge_buy(game, Int32(i)) != 0 { Haptics.tap() } else { audio.ui("ui_error"); Haptics.failure() }
            return
        }
    }
    @objc private func onHold(_ g: UILongPressGestureRecognizer) {
        if g.state == .began { nge_skip_intro(game) }
    }
    @objc private func pauseTapped() { audio.ui("ui_tap"); nge_set_paused(game, 1) }
    @objc private func resumeTapped() { audio.ui("ui_tap"); nge_set_paused(game, 0); last = CACurrentMediaTime() }
    @objc private func quitTapped() { audio.ui("ui_back"); nge_set_paused(game, 0); nge_open_menu(game) }
    @objc private func openSettings() { audio.ui("ui_tap"); settingsView.refresh(); settingsView.isHidden = false }

    // MARK: - Story after a win

    /// Boss levels show the chapter epilogue and a decision; the final siege shows the ending; otherwise back to the menu.
    private func showAfterVictory(level: Int) {
        let rtl = nge_language_is_rtl(game) != 0, cont = L(game, "ui.continue")
        let finish = { [weak self] in
            guard let self = self else { return }
            self.narrator.stop(); self.audio.ui("ui_confirm"); nge_open_menu(self.game)
        }
        if level == 104, nge_ending(game) >= 0 {
            let e = Int(nge_ending(game))
            audio.playMusic(["music_end_crown", "music_end_covenant", "music_end_ashes"][max(0, min(2, e))])
            story.show(title: L(game, "end.\(e).title"), body: L(game, "end.\(e).text"), prompt: nil, options: nil, continueTitle: cont, rtl: rtl, onChoose: nil, onClose: finish)
            return
        }
        let d = Int(nge_decision_pending(game))
        if d >= 0 {
            let ch = Int(nge_level_chapter(Int32(level)))
            story.show(title: L(game, "ch.\(ch)"), body: L(game, "epi.\(ch)"), prompt: L(game, "dec.\(d).prompt"), options: (1...3).map { L(game, "dec.\(d).\($0)") }, continueTitle: cont, rtl: rtl,
                       onChoose: { [weak self] o in
                           guard let self = self else { return }
                           _ = nge_decide(self.game, Int32(d), Int32(o)); SaveStore.save(from: self.game); finish()
                       }, onClose: finish)
            return
        }
        finish()
    }

    // MARK: - Frame loop

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime(); let dt = min(max(now - last, 0), 0.1); last = now
        vscale = max(0.5, bounds.height / 540)
        camera.viewW = Float(bounds.width / vscale); camera.viewH = Float(bounds.height / vscale)
        Hud.insetX = Float(max(safeAreaInsets.left, safeAreaInsets.right) / vscale); Hud.insetBottom = Float(safeAreaInsets.bottom / vscale)

        nge_update(game, dt)
        var s = NGEState(); nge_state(game, &s)
        let n = Int(unitBuffer.withUnsafeMutableBufferPointer { nge_units(game, $0.baseAddress, 320) })
        let inBattle = s.phase == Int32(NGE_PHASE_PLAY) || s.phase == Int32(NGE_PHASE_OVER)
        if inBattle { chapterForArt = Int(nge_level_chapter(s.level)) }
        if !centered && inBattle { camera.center(on: s.statueX0 + 20); centered = true } else { camera.clamp() }

        let ne = Int(eventBuffer.withUnsafeMutableBufferPointer { nge_poll_events(game, $0.baseAddress, 96) })
        if inBattle {
            let lx = camera.x + camera.visibleWidth / 2, half = camera.visibleWidth / 2
            for i in 0..<ne {
                let e = eventBuffer[i]; audio.handle(e, listenerX: lx, halfWidth: half); vfx.handle(e)
                if e.kind == Int32(NGE_EV_STATUE_HIT) && e.team != 0 { Haptics.thud() }
            }
        }
        if s.phase == Int32(NGE_PHASE_MENU) { vfx.ambientEmbers(cameraX: camera.x, visible: camera.visibleWidth) }
        vfx.update(Float(dt))

        if s.phase != lastPhase { onPhaseChange(s) }
        if s.phase == Int32(NGE_PHASE_INTRO) { narrateSubtitle() }
        updateSoundscape(s, unitCount: n)

        var hl: HudRect? = nil
        let step = Int(nge_tutorial_step(game))
        if step >= 0 && step <= 2 { hl = Hud.button(step, viewW: camera.viewW, viewH: camera.viewH) }
        else if step == 3 { hl = Hud.hero(viewW: camera.viewW, viewH: camera.viewH) }
        renderer?.draw(in: view, state: s, units: Array(unitBuffer[0..<n]), camera: camera, costs: costs, game: game, highlight: hl, vfx: vfx, chapter: inBattle ? chapterForArt : 0, dt: Float(dt))

        updateOverlay(s)
        adaptFrameRate(phase: s.phase)
    }

    private func onPhaseChange(_ s: NGEState) {
        let previous = lastPhase; lastPhase = s.phase
        narrator.stop()
        switch s.phase {
        case Int32(NGE_PHASE_INTRO):
            lastSubtitle = ""; audio.playMusic("music_intro")
        case Int32(NGE_PHASE_MENU):
            audio.playMusic("music_menu")
            if previous == Int32(NGE_PHASE_INTRO) || previous < 0 { menuScreen = .title; titleView.refresh() }
            else { menuScreen = .levels; levelMenu.refresh(startChapterFromProgress: true) }
        case Int32(NGE_PHASE_PLAY):
            audio.playMusic(battleTrack(level: Int(s.level)))
        default:                                                                                 // match over
            audio.stopMusic(fade: 0.4)
            audio.jingle(s.winner == 0 && s.objective != 5 ? "jingle_win" : "jingle_lose")
            if s.winner == 0 && s.objective != 5 { Haptics.success() } else { Haptics.failure() }
            if nge_save_dirty(game) != 0 { SaveStore.save(from: game) }
        }
    }

    private func battleTrack(level: Int) -> String {
        if level == 104 { return "music_final" }
        if level < 165 && nge_level_is_boss(Int32(level)) != 0 { return "music_boss" }
        switch Int(nge_level_chapter(Int32(level))) {
        case 0, 1: return "music_battle1"
        case 2, 3, 4: return "music_battle2"
        default: return "music_battle3"
        }
    }

    private func narrateSubtitle() {
        let sub = String(cString: nge_subtitle(game))
        if sub == lastSubtitle { return }
        lastSubtitle = sub
        if !sub.isEmpty { speak(sub) }
    }

    /// Weather, thunder and the crowd of a big battle form the ambient bed.
    private func updateSoundscape(_ s: NGEState, unitCount: Int) {
        guard s.phase == Int32(NGE_PHASE_PLAY) else { audio.setAmbience(rain: 0, wind: 0, crowd: 0, fire: 0); return }
        let w = s.weather, ch = Int(nge_level_chapter(s.level))
        let rain: Float = w == 1 ? 0.9 : (w == 4 ? 0.6 : 0)
        let wind: Float = w == 3 ? 0.7 : (w == 4 ? 0.7 : (w == 2 ? 0.25 : 0.12))
        let crowd = min(1, Float(unitCount) / 28) * 0.85
        audio.setAmbience(rain: rain, wind: wind, crowd: crowd, fire: ch == 6 ? 0.45 : 0)
        let now = CACurrentMediaTime()
        if (w == 1 || w == 4) && nge_is_paused(game) == 0 && now > nextThunder {
            if nextThunder > 0 { audio.play("thunder_\(Int.random(in: 0..<2))", volume: 0.8, minGap: 1) }
            nextThunder = now + Double.random(in: 9...24)
        }
    }

    /// Battery: the simulation runs at 30 Hz, so 30 fps is enough unless the player drags the camera; Low Power Mode, heat and the setting force 30.
    private func adaptFrameRate(phase: Int32) {
        let now = CACurrentMediaTime(); if now - lastFpsCheck < 0.5 { return }; lastFpsCheck = now
        let constrained = settings.batterySaver || ProcessInfo.processInfo.isLowPowerModeEnabled || ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
        let want = (phase == Int32(NGE_PHASE_PLAY) && touching && !constrained) ? 60 : 30
        if preferredFramesPerSecond != want { preferredFramesPerSecond = want }
    }

    // MARK: - Overlay (UIKit labels and screens above the Metal image)

    private func pt(_ r: HudRect) -> CGRect { CGRect(x: CGFloat(r.x) * vscale, y: CGFloat(r.y) * vscale, width: CGFloat(r.w) * vscale, height: CGFloat(r.h) * vscale) }

    private func updateOverlay(_ s: NGEState) {
        let W = bounds.width, H = bounds.height, vs = vscale, k = Theme.scale(for: self), ins = safeAreaInsets
        let rtl = nge_language_is_rtl(game) != 0
        let intro = s.phase == Int32(NGE_PHASE_INTRO), over = s.phase == Int32(NGE_PHASE_OVER), inMenu = s.phase == Int32(NGE_PHASE_MENU), playing = s.phase == Int32(NGE_PHASE_PLAY)
        let paused = nge_is_paused(game) != 0

        titleView.isHidden = !(inMenu && menuScreen == .title); levelMenu.isHidden = !(inMenu && menuScreen == .levels)
        for v in [titleView, levelMenu, pauseView, heroSelect, settingsView, chapterCard, story] as [UIView] where v.frame != bounds { v.frame = bounds }

        // pause
        pauseView.isHidden = !(paused && playing)
        pauseTitle.text = L(game, "ui.pause"); pauseTitle.font = .systemFont(ofSize: 36 * k, weight: .heavy)
        Theme.style(resumeButton, title: L(game, "ui.resume"), primary: true, k: k); Theme.style(pauseSettingsButton, title: L(game, "ui.settings"), primary: false, k: k); Theme.style(quitButton, title: L(game, "ui.to_menu"), primary: false, k: k)
        pauseTitle.frame = CGRect(x: 0, y: H * 0.16, width: W, height: 48 * k)
        let bw = 260 * k, bh = 52 * k, bx = (W - bw) / 2, by = H * 0.34
        resumeButton.frame = CGRect(x: bx, y: by, width: bw, height: bh); pauseSettingsButton.frame = CGRect(x: bx, y: by + bh + 14 * k, width: bw, height: bh); quitButton.frame = CGRect(x: bx, y: by + 2 * (bh + 14 * k), width: bw, height: bh)

        // intro
        subtitleLabel.isHidden = !intro; skipLabel.isHidden = !intro
        titleLabel.isHidden = !(intro && s.introTime > 100)
        if intro {
            subtitleLabel.font = .systemFont(ofSize: 24 * k, weight: .semibold); subtitleLabel.text = String(cString: nge_subtitle(game))
            subtitleLabel.frame = CGRect(x: W * 0.1, y: H * 0.76, width: W * 0.8, height: H * 0.17)
            skipLabel.font = .systemFont(ofSize: 13 * k); skipLabel.text = L(game, "ui.hold_skip"); skipLabel.frame = CGRect(x: 0, y: H * 0.075 + ins.top, width: W - 20 - ins.right, height: 18 * k)
            titleLabel.font = .systemFont(ofSize: 50 * k, weight: .heavy); titleLabel.text = L(game, "title"); titleLabel.frame = CGRect(x: W * 0.05, y: H * 0.17, width: W * 0.9, height: 64 * k)
        }

        // battle HUD
        let hud = playing || over
        goldLabel.isHidden = !hud; heroLabel.isHidden = !(playing && s.heroAlive != 0); objectiveLabel.isHidden = !hud
        buttonLabels.forEach { $0.isHidden = !playing }
        pauseButton.isHidden = !playing || paused
        pauseButton.titleLabel?.font = .systemFont(ofSize: 22 * k)
        pauseButton.frame = CGRect(x: W - 56 * k - ins.right, y: 6 * k, width: 48 * k, height: 38 * k); pauseButton.layer.cornerRadius = 10 * k
        if hud {
            goldLabel.font = .monospacedDigitSystemFont(ofSize: 18 * vs, weight: .bold); goldLabel.textAlignment = .left
            goldLabel.text = "\(s.gold)"
            goldLabel.frame = CGRect(x: CGFloat(34 + Hud.insetX) * vs, y: 12 * vs, width: 120 * vs, height: 26 * vs)
            var obj = s.objective == 5 ? "\(L(game, "ui.wave")) \(s.wave)  ·  \(L(game, "ui.best_wave")) \(s.bestWave)" : L(game, "obj.\(s.objective)")
            if s.timeLeft > 0 { obj += "  ·  \(Int(s.timeLeft) / 60):\(String(format: "%02d", Int(s.timeLeft) % 60))" }
            objectiveLabel.font = .systemFont(ofSize: 15 * k, weight: .semibold); objectiveLabel.text = obj
            objectiveLabel.frame = CGRect(x: 0, y: 8 * k, width: W, height: 22 * k)
        }
        if playing {
            for (i, l) in buttonLabels.enumerated() {
                let r = pt(Hud.button(i, viewW: camera.viewW, viewH: camera.viewH))
                l.font = .systemFont(ofSize: 12.5 * vs, weight: .bold); l.text = "\(L(game, "unit.\(i)")) · \(costs[i])"
                l.frame = CGRect(x: r.minX + 2, y: r.maxY - 30 * vs, width: r.width - 4, height: 18 * vs)
            }
            if s.heroAlive != 0 {
                let r = pt(Hud.hero(viewW: camera.viewW, viewH: camera.viewH))
                heroLabel.font = .systemFont(ofSize: 12 * vs, weight: .bold); heroLabel.text = "\(L(game, "hero.\(s.heroId)")) · \(L(game, "ability.\(s.heroId)"))"
                heroLabel.frame = CGRect(x: r.minX - 30 * vs, y: r.minY - 18 * vs, width: r.width + 60 * vs, height: 16 * vs)
            }
        }
        let tstep = Int(nge_tutorial_step(game))
        tutorialLabel.isHidden = tstep < 0 || paused || !playing
        if tstep >= 0 {
            tutorialLabel.font = .systemFont(ofSize: 15 * k, weight: .semibold); tutorialLabel.text = L(game, "tut.\(tstep)")
            tutorialLabel.frame = CGRect(x: W * 0.12, y: 36 * k, width: W * 0.76, height: 46 * k); tutorialLabel.layer.cornerRadius = 10 * k
        }

        // end of match
        bannerLabel.isHidden = !over; hintLabel.isHidden = !over
        if over {
            bannerLabel.font = .systemFont(ofSize: 56 * k, weight: .heavy)
            bannerLabel.text = s.objective == 5 ? "\(L(game, "ui.wave")) \(s.wave)" : (s.winner == 0 ? L(game, "ui.victory") : L(game, "ui.defeat"))
            bannerLabel.frame = CGRect(x: 0, y: H * 0.22, width: W, height: 72 * k)
            hintLabel.font = .systemFont(ofSize: 16 * k); hintLabel.text = L(game, s.winner == 0 && s.objective != 5 ? "ui.tap_continue" : "ui.tap_restart")
            hintLabel.frame = CGRect(x: 0, y: H * 0.22 + 78 * k, width: W, height: 22 * k)
        }
        _ = rtl
    }
}
