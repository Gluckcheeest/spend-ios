import AVFoundation
import Speech
import SwiftUI

/// Распознавание речи для ввода фразой. По возможности — на устройстве, без отправки звука.
@Observable
@MainActor
final class VoiceInput {
    var text = ""
    var isRecording = false
    var level: Double = 0
    var error: String?

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// Все языки, которые распознаёт iPhone: родные — сверху, остальные по алфавиту.
    static let languages: [(id: String, title: String)] = {
        let top = ["ru-RU", "en-US", "es-ES", "fr-FR", "uk-UA", "kk-KZ", "ro-RO", "de-DE", "it-IT", "pt-BR", "pl-PL", "tr-TR"]
        let all = SFSpeechRecognizer.supportedLocales().map(\.identifier).map { $0.replacingOccurrences(of: "_", with: "-") }
        let name: (String) -> String = { id in (AppLocale.locale.localizedString(forIdentifier: id) ?? id).capitalizedFirst }
        let rest = Set(all).subtracting(top).sorted { name($0) < name($1) }
        return (top.filter { all.isEmpty || all.contains($0) } + rest).map { ($0, name($0)) }
    }()
    static func locale(for lang: String) -> String {
        ["ru": "ru-RU", "en": "en-US", "es": "es-ES", "fr": "fr-FR", "uk": "uk-UA", "kk": "kk-KZ", "ro": "ro-RO", "de": "de-DE", "it": "it-IT", "pt": "pt-BR", "pl": "pl-PL", "tr": "tr-TR"][lang] ?? "ru-RU"
    }
    static var defaultLanguage: String { ["en": "en-US", "es": "es-ES", "fr": "fr-FR", "uk": "uk-UA", "kk": "kk-KZ", "ro": "ro-RO", "de": "de-DE", "it": "it-IT", "pt": "pt-BR", "pl": "pl-PL", "tr": "tr-TR"][AppLocale.language] ?? "ru-RU" }
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: Prefs.voiceLanguage ?? VoiceInput.defaultLanguage))
        ?? SFSpeechRecognizer()

    func toggle() {
        if isRecording { stop() } else { Task { await start() } }
    }

    func start() async {
        error = nil
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        guard speech == .authorized else { error = String(localized: "Разрешите распознавание речи в Настройках → Embera."); return }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard mic else { error = String(localized: "Разрешите доступ к микрофону в Настройках → Embera."); return }
        guard let recognizer, recognizer.isAvailable else { error = String(localized: "Распознавание речи сейчас недоступно."); return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
            req.addsPunctuation = false
            request = req

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(req) { [weak self] level in
                Task { @MainActor in self?.level = level }
            })
            engine.prepare()
            try engine.start()
            isRecording = true

            task = recognizer.recognitionTask(with: req, resultHandler: Self.resultHandler { [weak self] text, done in
                Task { @MainActor in
                    guard let self else { return }
                    if let text { self.text = text }
                    if done { self.stop() }
                }
            })
        } catch {
            self.error = String(localized: "Не удалось включить микрофон.")
            stop()
        }
    }

    func stop() {
        guard isRecording || task != nil else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        task = nil
        request = nil
        isRecording = false
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated private static func tapBlock(_ req: SFSpeechAudioBufferRecognitionRequest,
                                             _ onLevel: @escaping @Sendable (Double) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            req.append(buffer)
            onLevel(rms(buffer))
        }
    }

    nonisolated private static func resultHandler(_ cb: @escaping @Sendable (String?, Bool) -> Void) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, err in cb(result?.bestTranscription.formattedString, err != nil || (result?.isFinal ?? false)) }
    }

    nonisolated private static func rms(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let data = buffer.floatChannelData?[0] else { return 0 }
        let n = Int(buffer.frameLength)
        guard n > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<n { sum += data[i] * data[i] }
        return min(1, Double(sqrt(sum / Float(n))) * 12)
    }
}

/// Переливающееся свечение по краям экрана во время записи (как у Siri).
struct EdgeGlow: View {
    var active: Bool
    var level: Double
    var body: some View {
        TimelineView(.animation(paused: !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous)
                .strokeBorder(
                    AngularGradient(colors: [Palette.accent, Palette.cyan, Palette.violet, Palette.magenta, Palette.coral, Palette.amber, Palette.accent],
                                    center: .center, angle: .degrees(t * 90)),
                    lineWidth: 6 + level * 10
                )
                .blur(radius: 10 + level * 8)
                .overlay(
                    RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous)
                        .strokeBorder(AngularGradient(colors: [Palette.accent, Palette.cyan, Palette.violet, Palette.magenta, Palette.coral, Palette.accent],
                                                      center: .center, angle: .degrees(t * 90)), lineWidth: 2)
                )
        }
        .opacity(active ? 1 : 0)
        .animation(.easeInOut(duration: 0.4), value: active)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
