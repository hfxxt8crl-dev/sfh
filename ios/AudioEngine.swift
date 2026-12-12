import AVFoundation

/// Music (with cross-fades and ducking under the narrator), sound effects with variants, positional pan/volume, and weather/battle ambience.
final class AudioEngine {
    private let settings = Settings.shared
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var lastPlayed: [String: CFTimeInterval] = [:]
    private var music: AVAudioPlayer?
    private var musicName = ""
    private var musicBase: Float = 0.8
    private var ducked = false
    private var ambience: [String: AVAudioPlayer] = [:]
    private var ambTarget: [String: Float] = [:]

    /// name -> (loops, base volume)
    private static let tracks: [String: (Bool, Float)] = [
        "music_intro": (false, 0.9), "music_menu": (true, 0.8), "music_battle1": (true, 0.7), "music_battle2": (true, 0.7), "music_battle3": (true, 0.7),
        "music_boss": (true, 0.75), "music_final": (true, 0.8), "music_end_crown": (false, 0.85), "music_end_covenant": (false, 0.85), "music_end_ashes": (false, 0.85),
        "jingle_win": (false, 0.9), "jingle_lose": (false, 0.9),
    ]
    private static let sfxFiles: [String] = [
        "sword_0", "sword_1", "sword_2", "death_0", "death_1", "death_2", "bow_0", "bow_1", "arrowhit_0", "arrowhit_1", "mace_0", "mace_1", "musket_0", "musket_1",
        "pick_0", "pick_1", "coin_0", "coin_1", "statue_0", "statue_1", "cannon", "collapse", "horn", "spawn", "ui_tap", "ui_back", "ui_confirm", "ui_error",
        "thunder_0", "thunder_1", "ability_0", "ability_1", "ability_2", "ability_3", "ability_4", "ability_5",
    ]

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for n in AudioEngine.sfxFiles { pools[n] = (0..<3).compactMap { _ in load(n, "wav") } }
    }

    private func load(_ name: String, _ ext: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext), let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.prepareToPlay()
        return p
    }

    // MARK: Sound effects

    func play(_ name: String, volume: Float = 1, pan: Float = 0, minGap: Double = 0.04) {
        let now = CACurrentMediaTime()
        if let t = lastPlayed[name], now - t < minGap { return }
        guard let pool = pools[name], let p = pool.first(where: { !$0.isPlaying }) else { return }
        lastPlayed[name] = now
        p.volume = max(0, min(1, volume * settings.sfxVolume)); p.pan = max(-1, min(1, pan)); p.currentTime = 0; p.play()
    }

    /// Picks one of `count` variants (name_0, name_1, ...) at random so repeated hits never sound identical.
    func variant(_ base: String, _ count: Int, volume: Float = 1, pan: Float = 0, minGap: Double = 0.05) {
        play("\(base)_\(Int.random(in: 0..<count))", volume: volume, pan: pan, minGap: minGap)
    }

    func ui(_ name: String) { play(name, volume: 0.7, minGap: 0.02) }

    /// Maps a simulation event to sounds. `listenerX`/`halfWidth` (world units) give stereo pan and distance fading.
    func handle(_ e: NGEEvent, listenerX: Float, halfWidth: Float) {
        let dx = (e.x - listenerX) / max(halfWidth, 1)
        let vol = max(0, 1 - 0.55 * abs(dx))
        if vol < 0.05 { return }
        let pan = max(-0.8, min(0.8, dx * 0.8))
        switch e.kind {
        case Int32(NGE_EV_BUY): play("coin_\(Int.random(in: 0..<2))", volume: 0.8); play("spawn", volume: 0.35, pan: pan)
        case Int32(NGE_EV_ATTACK):
            let hero = Int(e.hero)
            switch e.type {
            case 0: variant("pick", 2, volume: 0.45 * vol, pan: pan)
            case 1: variant("sword", 3, volume: 0.7 * vol, pan: pan)
            case 2:
                variant("bow", 2, volume: 0.55 * vol, pan: pan, minGap: 0.06)
                let delay = Double(abs(e.tx - e.x)) / 55.0
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.variant("arrowhit", 2, volume: 0.45 * vol, pan: pan, minGap: 0.05) }
            case 3: variant("mace", 2, volume: 0.85 * vol, pan: pan)
            case 4: variant("musket", 2, volume: 0.9 * vol, pan: pan, minGap: 0.12)
            case 5:
                switch hero {
                case 1, 6: variant("musket", 2, volume: 0.95 * vol, pan: pan, minGap: 0.1)
                case 3: play("cannon", volume: 0.9 * vol, pan: pan, minGap: 0.3)
                case 5: variant("bow", 2, volume: 0.6 * vol, pan: pan)
                case 2, 7: variant("mace", 2, volume: 0.9 * vol, pan: pan)
                default: variant("sword", 3, volume: 0.8 * vol, pan: pan)
                }
            default: break
            }
        case Int32(NGE_EV_DEATH): variant("death", 3, volume: 0.6 * vol, pan: pan, minGap: 0.08)
        case Int32(NGE_EV_STATUE_HIT): variant("statue", 2, volume: 0.8 * vol, pan: pan, minGap: 0.12)
        case Int32(NGE_EV_ABILITY):
            if e.hero >= 0 && e.hero < 6 { play("ability_\(e.hero)", volume: 1.0, pan: pan, minGap: 0.2) } else { play("horn", volume: 0.9) }
        case Int32(NGE_EV_VICTORY): play("collapse", volume: 1.0, minGap: 0)
        default: break
        }
    }

    // MARK: Music

    private func musicTarget() -> Float { musicBase * settings.musicVolume * (ducked ? 0.35 : 1.0) }

    func playMusic(_ name: String) {
        if musicName == name { return }
        let old = music
        old?.setVolume(0, fadeDuration: 0.8)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { old?.stop() }
        musicName = name
        guard let info = AudioEngine.tracks[name], let p = load(name, "m4a") else { music = nil; return }
        musicBase = info.1
        p.numberOfLoops = info.0 ? -1 : 0
        p.volume = 0
        p.play()
        p.setVolume(musicTarget(), fadeDuration: 1.2)
        music = p
    }

    func stopMusic(fade: TimeInterval = 0.6) {
        let old = music
        old?.setVolume(0, fadeDuration: fade)
        DispatchQueue.main.asyncAfter(deadline: .now() + fade + 0.1) { old?.stop() }
        music = nil; musicName = ""
    }

    /// One-shot stinger (victory / defeat) over a ducked track.
    func jingle(_ name: String) {
        guard let info = AudioEngine.tracks[name], let p = load(name, "m4a") else { return }
        p.volume = info.1 * settings.musicVolume; p.play()
        _jingle = p
    }
    private var _jingle: AVAudioPlayer?

    /// Called when the narrator starts/stops speaking so the music gets out of the way.
    func setDucked(_ on: Bool) {
        ducked = on
        music?.setVolume(musicTarget(), fadeDuration: 0.4)
    }

    func refreshVolumes() { music?.volume = musicTarget() }

    // MARK: Ambience (rain, wind, battle crowd, fire)

    func setAmbience(rain: Float, wind: Float, crowd: Float, fire: Float) {
        ambTarget = ["amb_rain": rain, "amb_wind": wind, "amb_crowd": crowd, "amb_fire": fire]
        for (name, target) in ambTarget {
            let goal = target * settings.sfxVolume * 0.55
            if ambience[name] == nil {
                if target < 0.02 { continue }
                guard let p = load(name, "m4a") else { continue }
                p.numberOfLoops = -1; p.volume = 0; p.play(); ambience[name] = p
            }
            guard let p = ambience[name] else { continue }
            p.volume += (goal - p.volume) * 0.04
            if target < 0.02 && p.volume < 0.01 { p.stop(); ambience[name] = nil }
        }
    }

    func stopAmbience() { for (_, p) in ambience { p.stop() }; ambience.removeAll() }
}
