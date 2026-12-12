import AVFoundation

/// Reads the story aloud with the system's text-to-speech voices (English, Arabic, Chinese, Turkish).
/// iOS has no Kurdish voice, so Kurdish stays text-only.
final class Narrator: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Narrator()
    private let synth = AVSpeechSynthesizer()
    var onSpeakingChanged: ((Bool) -> Void)?

    private override init() {
        super.init()
        synth.delegate = self
    }

    static func voiceCode(for lang: Int) -> String? {
        switch lang {
        case 0: return "en-GB"
        case 1: return "ar-SA"
        case 3: return "zh-CN"
        case 4: return "tr-TR"
        default: return nil
        }
    }

    func hasVoice(lang: Int) -> Bool {
        guard let code = Narrator.voiceCode(for: lang) else { return false }
        return AVSpeechSynthesisVoice(language: code) != nil
    }

    @discardableResult
    func speak(_ text: String, lang: Int) -> Bool {
        let s = Settings.shared
        guard s.narrationOn, !text.isEmpty, let code = Narrator.voiceCode(for: lang), let voice = AVSpeechSynthesisVoice(language: code) else { return false }
        stop()
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86      // slower, storyteller pace
        u.pitchMultiplier = 0.88
        u.volume = s.narrationVolume
        u.preUtteranceDelay = 0.15
        synth.speak(u)
        return true
    }

    func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) { onSpeakingChanged?(true) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { onSpeakingChanged?(false) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { onSpeakingChanged?(false) }
}
