import AVFoundation

@MainActor final class Pronunciation {
    private let speaker = AVSpeechSynthesizer()

    func play(_ word: String) {
        stop()
        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB") ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.88
        speaker.speak(utterance)
    }

    func stop() { speaker.stopSpeaking(at: .immediate) }
}
