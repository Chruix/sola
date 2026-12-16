import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isRecording = false
    @Published var transcript = ""
    @Published var voiceEnergy: CGFloat = 0
    @Published var isSpeaking = false
    @Published var speakingMessageId: UUID?
    @Published var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let synthesizer = AVSpeechSynthesizer()
    private var onFinalHandler: ((String) -> Void)?
    private var onPartialHandler: ((String) -> Void)?
    private var stopping = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func toggleRecording(onPartial: @escaping (String) -> Void = { _ in }, onFinal: @escaping (String) -> Void) {
        if isRecording {
            stopRecording()
        } else {
            startRecording(onPartial: onPartial, onFinal: onFinal)
        }
    }

    func startRecording(onPartial: @escaping (String) -> Void = { _ in }, onFinal: @escaping (String) -> Void) {
        cancelRecording()
        errorMessage = nil
        transcript = ""
        stopping = false
        onPartialHandler = onPartial
        onFinalHandler = onFinal

        requestPermissions { [weak self] granted in
            guard let self else { return }
            if !granted {
                self.errorMessage = "请在系统设置中允许 Sola 访问麦克风与语音识别。"
                return
            }
            self.beginCapture()
        }
    }

    func stopRecording() {
        guard isRecording, !stopping else { return }
        stopping = true
        stopAudioEngine()
        recognitionRequest?.endAudio()

        let captured = transcript
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let self, self.stopping else { return }
            let finalHandler = self.onFinalHandler
            let text = self.transcript.isEmpty ? captured : self.transcript
            self.cleanupCapture()
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                finalHandler?(text)
            }
        }
    }

    func cancelRecording() {
        stopping = false
        onFinalHandler = nil
        onPartialHandler = nil
        cleanupCapture()
    }

    func speak(_ text: String, messageId: UUID?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if isSpeaking && speakingMessageId == messageId {
            stopSpeaking()
            return
        }
        synthesizer.stopSpeaking(at: .immediate)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN") ?? AVSpeechSynthesisVoice(language: Locale.current.identifier)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        speakingMessageId = messageId
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        speakingMessageId = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.speakingMessageId = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.speakingMessageId = nil
        }
    }

    private func requestPermissions(_ completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { authStatus in
            guard authStatus == .authorized else {
                Task { @MainActor in completion(false) }
                return
            }
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { micGranted in
                    Task { @MainActor in completion(micGranted) }
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { micGranted in
                    Task { @MainActor in completion(micGranted) }
                }
            }
        }
    }

    private func beginCapture() {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")) ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            errorMessage = "当前设备语音识别暂不可用。"
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self, weak request] buffer, _ in
                request?.append(buffer)
                let rms = Self.computeRMS(buffer: buffer)
                Task { @MainActor [weak self] in
                    guard let self, self.isRecording else { return }
                    self.voiceEnergy = self.voiceEnergy * 0.65 + rms * 0.35
                }
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.transcript = text
                        self.onPartialHandler?(text)
                        if result.isFinal {
                            let handler = self.onFinalHandler
                            self.cleanupCapture()
                            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                handler?(text)
                            }
                            return
                        }
                    }
                    if let error {
                        let wasStopping = self.stopping
                        let fallback = self.transcript
                        let handler = self.onFinalHandler
                        self.cleanupCapture()
                        if wasStopping && !fallback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            handler?(fallback)
                        } else if !wasStopping {
                            self.errorMessage = error.localizedDescription
                        }
                    }
                }
            }
        } catch {
            cleanupCapture()
            errorMessage = error.localizedDescription
        }
    }

    private func stopAudioEngine() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func cleanupCapture() {
        stopping = false
        isRecording = false
        voiceEnergy = 0
        stopAudioEngine()
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }

    nonisolated private static func computeRMS(buffer: AVAudioPCMBuffer) -> CGFloat {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameLength))
        return CGFloat(min(1, max(0, rms * 14)))
    }
}
