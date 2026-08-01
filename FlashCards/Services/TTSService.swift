import Foundation
import AVFoundation

/// Text-to-speech for Danish.
///
/// Prefers the enhanced/premium Magnus (male) or Sara (female) Danish voice,
/// falling back to any da-DK voice. Enhanced voices only exist if the user has
/// downloaded them in Settings → Accessibility → Spoken Content → Voices;
/// absence is handled gracefully.
///
/// Speech rate is the system default, not the slowed-down rate the Russian
/// beginner app used: the reader is fluent, and hearing a phrase at natural
/// speed with natural prosody is precisely the exposure this app is for.
@MainActor
@Observable
final class TTSService {
    enum Voice: String { case male, female }

    /// Current voice; surfaced in settings. Magnus = male, Sara = female.
    var voice: Voice = .male {
        didSet { if voice != oldValue { refreshCachedVoice() } }
    }

    private let synthesizer = AVSpeechSynthesizer()

    /// Resolved off-main and reused. `speechVoices()` is expensive on a cold
    /// cache, and on the Simulator every call blocks for seconds waiting out a
    /// broken voice-inventory XPC fetch before falling back (the
    /// "Error fetching voices: DecodingError" log) — never call it per-speak,
    /// and never on the main thread.
    private var cachedVoice: AVSpeechSynthesisVoice?

    init() {
        // Fire-and-forget: prewarm must not run synchronously here. The App
        // struct constructs this service before the first frame, so blocking
        // main on the voice inventory holds the whole launch on a white
        // screen (~30 s on the Simulator, where the inventory fetch times out).
        Task { await prewarm() }
    }

    /// The first utterance on a cold synthesizer is heavily delayed — and
    /// sometimes dropped outright — while CoreAudio lazily brings up the
    /// speech audio unit and `speechVoices()` loads the voice inventory. Speak
    /// a silent utterance shortly after launch so that one-time setup happens
    /// before the user's first button press — but after first frame, with the
    /// inventory load off the main thread. Session is mix-only here (no
    /// ducking) so the warm-up doesn't audibly dip other audio.
    private func prewarm() async {
        try? AVAudioSession.sharedInstance().setCategory(
            .playback, mode: .voicePrompt, options: [.mixWithOthers]
        )
        await refreshCachedVoiceNow()
        let utterance = AVSpeechUtterance(string: " ")
        utterance.volume = 0
        utterance.voice = cachedVoice
        synthesizer.speak(utterance)
    }

    func speak(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        configureSessionForPlayback()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        // If a speak races the launch prewarm, fall back to the default da-DK
        // voice rather than blocking on the full inventory scan.
        utterance.voice = cachedVoice ?? AVSpeechSynthesisVoice(language: "da-DK")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    private func refreshCachedVoice() {
        Task { await refreshCachedVoiceNow() }
    }

    private func refreshCachedVoiceNow() async {
        let identifier = await Self.bestVoiceIdentifier(for: voice)
        cachedVoice = identifier.flatMap { AVSpeechSynthesisVoice(identifier: $0) }
            ?? AVSpeechSynthesisVoice(language: "da-DK")
    }

    /// Best available voice for a selection. Runs the inventory scan on a
    /// dispatch queue, not the cooperative pool: `speechVoices()` blocks in
    /// sync XPC (seconds on the Simulator, whose voice fetch times out), and
    /// parking a width-limited cooperative thread on that trips the runtime's
    /// "unsafeForcedSync from Swift Concurrent context" diagnostic. Returns
    /// the identifier — a Sendable String — rather than the non-Sendable
    /// voice object.
    private nonisolated static func bestVoiceIdentifier(for selection: Voice) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let danish = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "da-DK" }
                let targetName = selection == .male ? "Magnus" : "Sara"
                let named = danish.filter { $0.name.localizedCaseInsensitiveContains(targetName) }
                let pool = named.isEmpty ? danish : named
                // Prefer premium > enhanced > default quality.
                continuation.resume(returning: pool.max { $0.quality.rawValue < $1.quality.rawValue }?.identifier)
            }
        }
    }

    /// Playback category matching the Russian app's, minus the listen/speak
    /// handoff it needed for speech recognition (this app has no STT).
    private func configureSessionForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playback,
            mode: .voicePrompt,
            options: [.interruptSpokenAudioAndMixWithOthers, .duckOthers]
        )
        try? session.setActive(true)
    }
}
