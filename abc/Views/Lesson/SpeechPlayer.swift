//
//  SpeechPlayer.swift
//  abc
//
//  Awaitable AVSpeechSynthesizer wrapper for the mini-lesson player: each
//  `speak` suspends until the utterance finishes, so script steps can never
//  talk over each other. Uses the same kid-friendly voice parameters as the
//  activity views.
//

import AVFoundation

@MainActor
final class SpeechPlayer: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var continuation: CheckedContinuation<Void, Never>?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Speaks and suspends until done. `rate` 0.4 matches the activities;
    /// 0.25 is the "slowly" voice for the end-of-lesson replay.
    func speak(_ text: String, languageCode: String?, rate: Float = 0.4) async {
        guard !text.isEmpty else { return }
        stop()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            continuation = cont
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: languageCode ?? "en-US")
            utterance.rate = rate
            utterance.pitchMultiplier = 1.1
            utterance.volume = 1.0
            synthesizer.speak(utterance)
        }
    }

    /// Stops speech immediately and releases any suspended `speak` call —
    /// safe to call at any time (e.g. the lesson is dismissed mid-sentence).
    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        resume()
    }

    /// Single resume point — nil-ing the continuation first makes a late
    /// delegate callback after `stop()` a no-op instead of a double resume.
    private func resume() {
        let cont = continuation
        continuation = nil
        cont?.resume()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.resume() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.resume() }
    }
}
