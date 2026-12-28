import AVFoundation
import Combine
import Speech

@MainActor
final class VoiceChatViewModel: ObservableObject {
    @Published var transcript = ""
    @Published var isRecording = false
    @Published var isRequestingPermission = false
    @Published var isFinalizing = false
    @Published var errorMessage: String?
    @Published var speaksReplies = true

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognition: SFSpeechRecognitionTask?
    private let speaker = AVSpeechSynthesizer()
    private var permissionRequest: UUID?
    private var activeRecordingID: UUID?

    func start(locale: Locale) {
        guard !isRecording, !isFinalizing, permissionRequest == nil else { return }
        do { try PurchaseStore.shared.requireAccess(to: .voiceChat) }
        catch { errorMessage = error.localizedDescription; return }
        guard let localeIdentifier = Self.supportedSpeechLocale(for: locale) else {
            errorMessage = "Speech recognition is not available for \(locale.localizedString(forIdentifier: locale.identifier) ?? locale.identifier). Choose another app language or type your question."
            return
        }
        let requestID = UUID()
        permissionRequest = requestID
        isRequestingPermission = true
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self, self.permissionRequest == requestID else { return }
                guard status == .authorized else {
                    self.errorMessage = "Speech recognition is not allowed. Enable it in System Settings."
                    self.permissionRequest = nil
                    self.isRequestingPermission = false
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { allowed in
                    Task { @MainActor in
                        guard self.permissionRequest == requestID else { return }
                        self.permissionRequest = nil
                        self.isRequestingPermission = false
                        if allowed { self.beginRecording(localeIdentifier: localeIdentifier) }
                        else { self.errorMessage = "Microphone access was denied. Enable it in System Settings." }
                    }
                }
            }
        }
    }

    private static func supportedSpeechLocale(for preferred: Locale) -> String? {
        let supported = SFSpeechRecognizer.supportedLocales()
        let preferredID = preferred.identifier.lowercased()
        if let exact = supported.first(where: { $0.identifier.lowercased() == preferredID }) {
            return exact.identifier
        }
        let preferredLanguage = preferredID.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)
        guard let preferredLanguage else { return nil }
        return supported
            .filter { $0.identifier.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) == preferredLanguage }
            .sorted { $0.identifier < $1.identifier }
            .first?.identifier
    }

    private func beginRecording(localeIdentifier: String) {
        guard !isRecording, let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)), recognizer.isAvailable else {
            errorMessage = "Speech recognition is unavailable right now."
            return
        }
        do {
            transcript = ""
            errorMessage = nil
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                errorMessage = "No microphone input is available. Connect a microphone and try again."
                self.request = nil
                return
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()
            isRecording = true
            isFinalizing = false
            let recordingID = UUID()
            activeRecordingID = recordingID
            recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self, self.activeRecordingID == recordingID else { return }
                    if let result { self.transcript = result.bestTranscription.formattedString }
                    if let error { self.errorMessage = error.localizedDescription }
                    if error != nil || result?.isFinal == true { self.finishRecording(recordingID: recordingID) }
                }
            }
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            isRecording = false
            activeRecordingID = nil
            request = nil
            errorMessage = error.localizedDescription
        }
    }

    func stop() {
        permissionRequest = nil
        isRequestingPermission = false
        speaker.stopSpeaking(at: .immediate)
        guard isRecording else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        isRecording = false
        isFinalizing = recognition != nil
        if recognition == nil, let activeRecordingID { finishRecording(recordingID: activeRecordingID) }
        else { recognition?.finish() }
    }

    func cancel() {
        permissionRequest = nil
        isRequestingPermission = false
        if isRecording {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        recognition?.cancel()
        recognition = nil
        request?.endAudio()
        request = nil
        activeRecordingID = nil
        isRecording = false
        isFinalizing = false
        speaker.stopSpeaking(at: .immediate)
    }

    private func finishRecording(recordingID: UUID) {
        guard activeRecordingID == recordingID else { return }
        if isRecording {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        recognition = nil
        request = nil
        activeRecordingID = nil
        isRecording = false
        isFinalizing = false
    }

    func speak(_ text: String, locale: Locale) {
        guard speaksReplies else { return }
        speaker.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: locale.identifier)
        speaker.speak(utterance)
    }
}
