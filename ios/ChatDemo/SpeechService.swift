import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    @Published var isRecording = false
    @Published var transcript = ""
    @Published var voiceEnergy: CGFloat = 0
    @Published var waveformLevels: [CGFloat] = Array(repeating: 0.04, count: 40)
    @Published var isSpeaking = false
    @Published var isPaused = false
    @Published var playbackRate: Float = 1.0
    @Published var speakingMessageId: UUID?
    @Published var errorMessage: String?

    /// 当处于沉浸语音模式时保持 `.playAndRecord + .voiceChat`（硬件 AEC 回声消除），避免朗读切回 `.playback` 打断麦克风链路。
    var voiceModeActive = false

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?

    private var onFinalHandler: ((String) -> Void)?
    private var onPartialHandler: ((String) -> Void)?
    private var onBargeInHandler: (() -> Void)?
    private var onIdleRestartHandler: (() -> Void)?
    private var onSpeechFinishedHandler: (() -> Void)?

    private var stopping = false
    private var activeSessionToken = UUID()

    // 免提连续语音 VAD 状态机
    private var handsFreeActive = false
    private var speechDetectedInUtterance = false
    private var lastSpeechActivityAt: Date?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func toggleRecording(
        handsFree: Bool = false,
        onBargeIn: (() -> Void)? = nil,
        onIdleRestart: (() -> Void)? = nil,
        onPartial: @escaping (String) -> Void = { _ in },
        onFinal: @escaping (String) -> Void
    ) {
        if isRecording {
            stopRecording()
        } else {
            startRecording(
                handsFree: handsFree,
                onBargeIn: onBargeIn,
                onIdleRestart: onIdleRestart,
                onPartial: onPartial,
                onFinal: onFinal
            )
        }
    }

    func startRecording(
        handsFree: Bool = false,
        onBargeIn: (() -> Void)? = nil,
        onIdleRestart: (() -> Void)? = nil,
        onPartial: @escaping (String) -> Void = { _ in },
        onFinal: @escaping (String) -> Void
    ) {
        cancelRecording()
        errorMessage = nil
        transcript = ""
        stopping = false
        handsFreeActive = handsFree
        speechDetectedInUtterance = false
        lastSpeechActivityAt = nil
        onBargeInHandler = onBargeIn
        onIdleRestartHandler = onIdleRestart
        onPartialHandler = onPartial
        onFinalHandler = onFinal

        let token = UUID()
        activeSessionToken = token

        requestPermissions { [weak self] granted in
            guard let self, self.activeSessionToken == token else { return }
            if !granted {
                self.errorMessage = "请在系统设置中允许 Sola 访问麦克风与语音识别。"
                return
            }
            self.beginCapture(token: token)
        }
    }

    func stopRecording() {
        guard isRecording, !stopping else { return }
        stopping = true
        let token = activeSessionToken
        let captured = transcript
        stopAudioEngine()
        recognitionRequest?.endAudio()

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self, self.stopping, self.activeSessionToken == token else { return }
            let text = self.transcript.isEmpty ? captured : self.transcript
            self.finishRecognitionCycle(text: text, token: token)
        }
    }

    func cancelRecording() {
        activeSessionToken = UUID()
        stopping = false
        handsFreeActive = false
        onBargeInHandler = nil
        onIdleRestartHandler = nil
        onFinalHandler = nil
        onPartialHandler = nil
        cleanupCapture()
    }

    func deactivateVoiceModeSession() {
        voiceModeActive = false
        cancelRecording()
        stopSpeaking()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func speak(
        _ text: String,
        messageId: UUID?,
        voiceConfig: VoiceServiceConfig = .default,
        keepPlayAndRecord: Bool = false,
        onFinished: (() -> Void)? = nil
    ) {
        let cleaned = Self.sanitizeForSpeech(text)
        guard !cleaned.isEmpty else {
            onFinished?()
            return
        }
        if isSpeaking && speakingMessageId == messageId && onFinished == nil {
            stopSpeaking()
            return
        }
        stopSpeaking()
        onSpeechFinishedHandler = onFinished

        let useDuplex = keepPlayAndRecord || voiceModeActive

        if voiceConfig.ttsProvider == .openai && !voiceConfig.origin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            speakingMessageId = messageId
            isSpeaking = true
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let data = try await APIClient.synthesizeSpeech(config: voiceConfig, text: String(cleaned.prefix(3500)))
                    guard self.speakingMessageId == messageId else { return }
                    self.configurePlaybackSession(duplexVoiceChat: useDuplex)
                    let player = try AVAudioPlayer(data: data)
                    player.delegate = self
                    player.enableRate = true
                    player.rate = self.playbackRate
                    self.audioPlayer = player
                    self.isPaused = false
                    player.play()
                } catch {
                    guard self.speakingMessageId == messageId else { return }
                    self.speakWithSystem(cleaned, messageId: messageId, duplexVoiceChat: useDuplex)
                }
            }
            return
        }

        speakWithSystem(cleaned, messageId: messageId, duplexVoiceChat: useDuplex)
    }

    private func speakWithSystem(_ cleaned: String, messageId: UUID?, duplexVoiceChat: Bool) {
        configurePlaybackSession(duplexVoiceChat: duplexVoiceChat)
        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN") ?? AVSpeechSynthesisVoice(language: Locale.current.identifier)
        utterance.rate = mappedSpeechRate()
        speakingMessageId = messageId
        isPaused = false
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func togglePauseSpeaking() {
        guard isSpeaking else { return }
        if let player = audioPlayer {
            if player.isPlaying {
                player.pause()
                isPaused = true
            } else {
                player.play()
                isPaused = false
            }
            return
        }
        if synthesizer.isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
        } else if synthesizer.isSpeaking {
            synthesizer.pauseSpeaking(at: .immediate)
            isPaused = true
        }
    }

    func cyclePlaybackRate() {
        if playbackRate < 1.25 {
            playbackRate = 1.5
        } else if playbackRate < 1.75 {
            playbackRate = 2.0
        } else {
            playbackRate = 1.0
        }
        if let player = audioPlayer {
            player.enableRate = true
            player.rate = playbackRate
        }
    }

    private func mappedSpeechRate() -> Float {
        let base = AVSpeechUtteranceDefaultSpeechRate
        if playbackRate >= 1.9 {
            return min(AVSpeechUtteranceMaximumSpeechRate, base * 1.38)
        } else if playbackRate >= 1.4 {
            return min(AVSpeechUtteranceMaximumSpeechRate, base * 1.20)
        }
        return base
    }

    func stopSpeaking() {
        onSpeechFinishedHandler = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        audioPlayer?.stop()
        audioPlayer = nil
        isPaused = false
        isSpeaking = false
        speakingMessageId = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let cb = self.onSpeechFinishedHandler
            self.onSpeechFinishedHandler = nil
            self.isSpeaking = false
            self.speakingMessageId = nil
            cb?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.speakingMessageId = nil
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let cb = self.onSpeechFinishedHandler
            self.onSpeechFinishedHandler = nil
            self.audioPlayer = nil
            self.isSpeaking = false
            self.speakingMessageId = nil
            cb?()
        }
    }

    // MARK: - Permissions & Audio Session

    private func configurePlaybackSession(duplexVoiceChat: Bool) {
        let session = AVAudioSession.sharedInstance()
        if duplexVoiceChat {
            try? session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP]
            )
        } else {
            try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        }
        try? session.setActive(true)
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

    private func beginCapture(token: UUID) {
        guard activeSessionToken == token else { return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
                ?? SFSpeechRecognizer(locale: Locale.current)
                ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            errorMessage = "当前设备语音识别暂不可用。"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: voiceModeActive ? .voiceChat : .measurement,
                options: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP]
            )
            try session.setActive(true)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if #available(iOS 16.0, *) {
                request.addsPunctuation = true
            }
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            inputNode.removeTap(onBus: 0)
            var format = inputNode.outputFormat(forBus: 0)
            if format.sampleRate <= 0 || format.channelCount == 0 {
                audioEngine.reset()
                format = inputNode.outputFormat(forBus: 0)
            }
            let tapFormat: AVAudioFormat? = (format.sampleRate > 0 && format.channelCount > 0) ? format : nil

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: tapFormat) { [weak self, weak request] buffer, _ in
                request?.append(buffer)
                let rms = Self.computeRMS(buffer: buffer)
                Task { @MainActor [weak self] in
                    guard let self, self.isRecording, self.activeSessionToken == token else { return }
                    let smoothed = self.voiceEnergy * 0.62 + rms * 0.38
                    self.voiceEnergy = smoothed
                    var levels = self.waveformLevels
                    if !levels.isEmpty {
                        levels.removeFirst()
                        levels.append(min(1, max(0.04, smoothed)))
                        self.waveformLevels = levels
                    }
                    self.stepVad(energy: smoothed)
                }
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self, self.activeSessionToken == token else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        if text != self.transcript {
                            self.transcript = text
                            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                self.speechDetectedInUtterance = true
                                self.lastSpeechActivityAt = Date()
                            }
                            self.onPartialHandler?(text)
                        }
                        if result.isFinal {
                            self.finishRecognitionCycle(text: text, token: token)
                            return
                        }
                    }
                    if let error {
                        let wasStopping = self.stopping
                        let fallback = self.transcript
                        let nsErr = error as NSError
                        let isNoSpeechOrCancel = Self.isBenignSpeechError(nsErr)
                        let idleHandler = self.onIdleRestartHandler
                        let isHandsFree = self.handsFreeActive

                        if wasStopping || !fallback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            self.finishRecognitionCycle(text: fallback, token: token)
                        } else {
                            self.cleanupCapture()
                            if isNoSpeechOrCancel {
                                if isHandsFree {
                                    idleHandler?()
                                }
                            } else {
                                self.errorMessage = Self.localizedSpeechError(nsErr)
                            }
                        }
                    }
                }
            }
        } catch {
            cleanupCapture()
            errorMessage = "语音启动失败：\(error.localizedDescription)"
        }
    }

    private func finishRecognitionCycle(text: String, token: UUID) {
        guard activeSessionToken == token else { return }
        activeSessionToken = UUID()
        let finalHandler = onFinalHandler
        onFinalHandler = nil
        onPartialHandler = nil
        onIdleRestartHandler = nil
        cleanupCapture()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            finalHandler?(trimmed)
        }
    }

    private func stepVad(energy: CGFloat) {
        guard handsFreeActive && !stopping else { return }
        if isSpeaking {
            // 开启硬件 .voiceChat AEC 后，仅在显著人声开口时触发打断
            if energy > 0.48 {
                stopSpeaking()
                onBargeInHandler?()
                speechDetectedInUtterance = true
                lastSpeechActivityAt = Date()
            }
            return
        }

        if energy > 0.14 {
            speechDetectedInUtterance = true
            lastSpeechActivityAt = Date()
        } else if speechDetectedInUtterance,
                  let last = lastSpeechActivityAt,
                  Date().timeIntervalSince(last) >= 1.35,
                  !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            stopRecording()
        }
    }

    private func stopAudioEngine() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        if !voiceModeActive && !isSpeaking {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func cleanupCapture() {
        stopping = false
        isRecording = false
        voiceEnergy = 0
        waveformLevels = Array(repeating: 0.04, count: 40)
        speechDetectedInUtterance = false
        lastSpeechActivityAt = nil
        stopAudioEngine()
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }

    private static func isBenignSpeechError(_ error: NSError) -> Bool {
        if error.domain == "kAFAssistantErrorDomain" {
            // 203/209/216/301: 取消/无输入/超时；1110: 未检测到语音 (No speech detected)
            return [203, 209, 216, 301, 1110].contains(error.code)
        }
        return error.code == 1110 || error.code == 216 || error.code == 301
    }

    private static func localizedSpeechError(_ error: NSError) -> String {
        if error.domain == "kLSRErrorDomain" || error.localizedDescription.lowercased().contains("siri") {
            return "请先在系统「设置 → 键盘」中启用听写功能，或检查语音识别权限。"
        }
        return "语音识别中断：\(error.localizedDescription)"
    }

    private static func sanitizeForSpeech(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        // 跳过超长代码块正文，避免朗读一堆符号
        text = text.replacingOccurrences(of: "```[\\s\\S]*?```", with: "。代码部分已省略。", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\$\\$[\\s\\S]*?\\$\\$", with: " 公式 ", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\[([^\\]]+)\\]\\([^\\)]+\\)", with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: "[#*`~_>|]", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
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
