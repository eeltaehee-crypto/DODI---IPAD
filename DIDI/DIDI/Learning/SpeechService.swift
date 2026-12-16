import AVFoundation
import Speech
import SwiftUI

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var speaking = false
    @Published private(set) var listening = false
    @Published private(set) var preparing = false
    @Published private(set) var message = ""
    private let synthesizer = AVSpeechSynthesizer()
    private let audio = AVAudioEngine()
    private var recognition: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var tapInstalled = false
    private var token = 0
    private var timeout: Task<Void, Never>?
    private var latest = ""
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        synthesizer.delegate = self
        for name in [AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                if name == AVAudioSession.routeChangeNotification {
                    let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                    guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                } else {
                    let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                    guard type == AVAudioSession.InterruptionType.began.rawValue else { return }
                }
                Task { @MainActor [weak self] in
                    guard let self, self.listening || self.preparing else { return }
                    self.stop()
                    self.message = "마이크가 중단되었어요. 다시 누르거나 터치로 대답해 주세요."
                }
            })
        }
    }

    func speak(_ text: String) {
        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = 0.42
            speaking = true
            synthesizer.speak(utterance)
        } catch { message = "소리를 재생하지 못했어요. 자막으로 함께 해요." }
    }

    func listen(consent: Bool, expected: [String], onAnswer: @escaping (String) -> Void) {
        stop()
        guard consent else { message = "보호자 설정에서 마이크 사용에 동의한 후 이용할 수 있어요. 터치로 대답해도 좋아요."; return }
        let current = token
        preparing = true
        Task {
            let permission = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
            guard current == token else { return }
            guard permission == .authorized else { preparing = false; message = "음성 인식 권한이 없어요. 터치로 대답해 주세요."; return }
            let microphone = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { continuation.resume(returning: $0) }
            }
            guard current == token else { return }
            guard microphone, let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
                  recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
                preparing = false
                message = "기기 내 영어 음성 인식을 사용할 수 없어요. 터치로 이어갈 수 있어요."
                return
            }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
                try session.setActive(true)
                let request = SFSpeechAudioBufferRecognitionRequest()
                request.requiresOnDeviceRecognition = true
                request.shouldReportPartialResults = true
                request.contextualStrings = expected
                self.request = request
                let input = audio.inputNode
                let format = input.outputFormat(forBus: 0)
                guard format.sampleRate > 0, format.channelCount > 0 else { throw CameraFailure.message("마이크를 사용할 수 없습니다.") }
                input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
                tapInstalled = true
                recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let final = result?.isFinal == true
                    let failed = error != nil
                    Task { @MainActor [weak self] in
                        guard let self, self.token == current else { return }
                        if let text { self.latest = text }
                        if final {
                            let answer = self.latest
                            self.stop()
                            if !answer.isEmpty { onAnswer(answer) }
                        } else if failed {
                            self.stop()
                            self.message = "잘 듣지 못했어요. 다시 말하거나 터치해 주세요."
                        }
                    }
                }
                audio.prepare()
                try audio.start()
                preparing = false
                listening = true
                message = "듣고 있어요…"
                timeout = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(7)) } catch { return }
                    guard let self, self.token == current else { return }
                    let answer = self.latest
                    self.stop()
                    if answer.isEmpty { self.message = "천천히 다시 말하거나 터치해 주세요." }
                    else { onAnswer(answer) }
                }
            } catch {
                stop()
                message = "마이크를 시작하지 못했어요. 터치로 대답해 주세요."
            }
        }
    }

    func stop() {
        token += 1
        timeout?.cancel(); timeout = nil
        if audio.isRunning { audio.stop() }
        if tapInstalled { audio.inputNode.removeTap(onBus: 0); tapInstalled = false }
        request?.endAudio(); request = nil
        recognition?.cancel(); recognition = nil
        synthesizer.stopSpeaking(at: .immediate)
        speaking = false; listening = false; preparing = false; latest = ""; message = ""
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, !self.synthesizer.isSpeaking else { return }
            self.speaking = false
            if !self.listening && !self.preparing {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }
}
