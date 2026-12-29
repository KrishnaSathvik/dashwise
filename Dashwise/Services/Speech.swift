import AVFoundation
import Speech
import SwiftUI

/// Reads an answer aloud, for a driver who can't look at the phone for long.
@MainActor @Observable final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false
    @ObservationIgnored private lazy var voice: AVSpeechSynthesizer = { let v = AVSpeechSynthesizer(); v.delegate = self; return v }()

    func toggle(_ text: String) { isSpeaking ? stop() : say(text) }
    func say(_ text: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        isSpeaking = true
        voice.speak(u)
    }
    func stop() { if isSpeaking { voice.stopSpeaking(at: .immediate); isSpeaking = false } }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }
}

/// Turns speech into words on the phone itself. Nothing is recorded or sent.
@MainActor @Observable final class Listener {
    enum Status: Equatable { case idle, listening, refused, unavailable }
    private(set) var status = Status.idle
    private(set) var text = ""
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?

    func toggle() async { if status == .listening { stop() } else { await start() } }

    func start() async {
        if Launch.isDenied { status = .refused; return }
        guard await Self.askSpeech(), await AVAudioApplication.requestRecordPermission() else { status = .refused; return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")), recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else { status = .unavailable; return }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { status = .unavailable; return }
            Self.tap(input, format, request)
            engine.prepare()
            try engine.start()
        } catch { status = .unavailable; return }
        self.request = request
        text = ""
        status = .listening
        task = Self.recognize(recognizer, request) { [weak self] words, isLast in
            Task { @MainActor in
                guard let self, self.status == .listening else { return }
                if let words { self.text = words }
                if isLast { self.stop() }
            }
        }
    }
    func stop() {
        guard status == .listening else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil; task = nil
        status = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // These run on Apple's own queues, so they must not belong to the main actor.
    nonisolated private static func askSpeech() async -> Bool {
        await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
    }
    nonisolated private static func tap(_ node: AVAudioInputNode, _ format: AVAudioFormat, _ request: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }
    nonisolated private static func recognize(_ r: SFSpeechRecognizer, _ request: SFSpeechAudioBufferRecognitionRequest, _ done: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        r.recognitionTask(with: request) { result, error in done(result?.bestTranscription.formattedString, error != nil || result?.isFinal == true) }
    }
}
