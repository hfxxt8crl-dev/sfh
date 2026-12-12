import Foundation

/// User settings, persisted in UserDefaults.
final class Settings {
    static let shared = Settings()
    var musicVolume: Float { didSet { UserDefaults.standard.set(musicVolume, forKey: "musicVolume") } }
    var sfxVolume: Float { didSet { UserDefaults.standard.set(sfxVolume, forKey: "sfxVolume") } }
    var narrationVolume: Float { didSet { UserDefaults.standard.set(narrationVolume, forKey: "narrationVolume") } }
    var narrationOn: Bool { didSet { UserDefaults.standard.set(narrationOn, forKey: "narrationOn") } }
    var haptics: Bool { didSet { UserDefaults.standard.set(haptics, forKey: "haptics") } }
    var batterySaver: Bool { didSet { UserDefaults.standard.set(batterySaver, forKey: "batterySaver") } }

    private init() {
        let d = UserDefaults.standard
        func f(_ key: String, _ fallback: Float) -> Float { d.object(forKey: key) == nil ? fallback : d.float(forKey: key) }
        func b(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) == nil ? fallback : d.bool(forKey: key) }
        musicVolume = f("musicVolume", 0.8)
        sfxVolume = f("sfxVolume", 0.9)
        narrationVolume = f("narrationVolume", 1.0)
        narrationOn = b("narrationOn", true)
        haptics = b("haptics", true)
        batterySaver = b("batterySaver", false)
    }
}
