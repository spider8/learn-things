import Foundation
import FoundationModels
import Observation
import Synchronization

/// Who writes the explanation: the Mac's model, or a fake one for tests and for `-explain`.
public protocol ExplanationModel: Sendable {
    func availability(in language: AppLanguage) -> ExplainAvailability
    /// The text accumulated so far, on each partial.
    func stream(instructions: String, prompt: String, language: AppLanguage) -> AsyncThrowingStream<String, any Error>
    func problem(for error: any Error) -> ExplainProblem
}

/// The FoundationModels model that runs on the Mac. Only that one: `SystemLanguageModel` doesn't
/// leave the device, and no other model of the framework is used (docs/explain-my-error.md,
/// Privacidade).
public struct SystemExplanationModel: ExplanationModel {
    public init() {}

    public func availability(in language: AppLanguage) -> ExplainAvailability {
        let model = SystemLanguageModel.default
        let availability = model.availability
        return Self.map(availability, speaks: availability == .available && model.supportsLocale(language.locale))
    }

    static func map(_ availability: SystemLanguageModel.Availability, speaks: Bool) -> ExplainAvailability {
        switch availability {
        case .available: speaks ? .available : .unavailable(.language)
        case .unavailable(.deviceNotEligible): .ineligible
        case .unavailable(.appleIntelligenceNotEnabled): .unavailable(.appleIntelligenceOff)
        case .unavailable(.modelNotReady): .unavailable(.notReady)
        case .unavailable: .unavailable(.failed)
        }
    }

    public func stream(instructions: String, prompt: String, language: AppLanguage) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    // One session per request, with no history: each error is independent, and a
                    // history would eat the model's small context.
                    let session = LanguageModelSession(instructions: instructions)
                    for try await snapshot in session.streamResponse(to: prompt) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func problem(for error: any Error) -> ExplainProblem {
        Self.problem(for: error)
    }

    /// On macOS 27 errors arrive as `LanguageModelError`; on 26, as
    /// `LanguageModelSession.GenerationError`, deprecated in the 27 SDK.
    static func problem(for error: any Error) -> ExplainProblem {
        if #available(macOS 27, *), let error = error as? LanguageModelError {
            return switch error {
            case .contextSizeExceeded: .tooLong
            case .guardrailViolation, .refusal: .refused
            case .rateLimited: .busy
            case .unsupportedLanguageOrLocale: .language
            default: .failed
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            return switch error {
            case .exceededContextWindowSize: .tooLong
            case .guardrailViolation, .refusal: .refused
            case .rateLimited, .concurrentRequests: .busy
            case .unsupportedLanguageOrLocale: .language
            default: .failed
            }
        }
        return .failed
    }
}

/// A model that asks nobody: it answers a fixed text, one word at a time, or fakes each unavailable
/// case. It is the one for `-explain` (to see the states in the VM, which has no Apple
/// Intelligence) and for the tests.
public struct ScriptedExplanationModel: ExplanationModel {
    public enum Script: Sendable, Equatable {
        case answer(en: String, pt: String)
        /// Writes a few words and fails.
        case failure(ExplainProblem)
    }

    public var state: ExplainAvailability
    public var script: Script
    public var delay: Duration
    /// How many requests reached the model.
    public let requests = Counter()

    public init(state: ExplainAvailability = .available, script: Script = .answer(en: Self.sampleEN, pt: Self.samplePT), delay: Duration = .milliseconds(40)) {
        self.state = state
        self.script = script
        self.delay = delay
    }

    /// `-explain off|not-ready|language|ineligible|error|fake`; any other value or none, nil.
    public init?(launch option: String?) {
        switch option?.lowercased() {
        case "fake": self.init()
        case "off": self.init(state: .unavailable(.appleIntelligenceOff))
        case "not-ready": self.init(state: .unavailable(.notReady))
        case "language": self.init(state: .unavailable(.language))
        case "ineligible": self.init(state: .ineligible)
        case "error": self.init(script: .failure(.failed))
        default: return nil
        }
    }

    public func availability(in language: AppLanguage) -> ExplainAvailability { state }

    public func stream(instructions: String, prompt: String, language: AppLanguage) -> AsyncThrowingStream<String, any Error> {
        requests.increment()
        let script = script, delay = delay
        return AsyncThrowingStream { continuation in
            let task = Task {
                let words: [Substring]
                switch script {
                case .answer(let en, let pt): words = language.t(en, pt).split(separator: " ", omittingEmptySubsequences: false)
                case .failure: words = language.t("Reading the error and the", "Lendo o erro e o").split(separator: " ")
                }
                var text = ""
                for (i, word) in words.enumerated() {
                    try? await Task.sleep(for: delay)
                    if Task.isCancelled { return continuation.finish() }
                    text += (i == 0 ? "" : " ") + word
                    continuation.yield(text)
                }
                if case .failure(let problem) = script {
                    continuation.finish(throwing: ScriptedFailure(problem: problem))
                } else {
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func problem(for error: any Error) -> ExplainProblem {
        (error as? ScriptedFailure)?.problem ?? .failed
    }

    struct ScriptedFailure: Error {
        let problem: ExplainProblem
    }

    public final class Counter: Sendable {
        private let value = Mutex(0)
        public var count: Int { value.withLock { $0 } }
        func increment() { value.withLock { $0 += 1 } }
    }

    public static let sampleEN = """
        This is a test explanation written by the app, not by the model (`-explain fake`). The compiler says the value was **moved** on line 4: after you pass it to the function, it no longer belongs to `main`.

        - Look at line 4 and see whether you can pass a reference (`&text`) instead of the value.
        - Line 6 uses it again, which is where the error shows up.
        """
    public static let samplePT = """
        Esta é uma explicação de teste, escrita pelo app e não pelo modelo (`-explain fake`). O compilador diz que o valor foi **movido** na linha 4: depois de passá-lo para a função, ele não pertence mais a `main`.

        - Olhe a linha 4 e veja se dá para passar uma referência (`&texto`) em vez do valor.
        - A linha 6 o usa de novo, e é aí que o erro aparece.
        """
}

/// The explanation open in the app: one at a time. Each screen opens its own with a key (the
/// exercise, the run and the error) and only shows the card while the key is its own.
@MainActor
@Observable
public final class ErrorExplainer {
    public enum Phase: Equatable, Sendable {
        case generating
        case done
        /// The learner pressed Stop: the text stays as it was.
        case stopped
        case problem(ExplainProblem)
    }

    public private(set) var key: String?
    public private(set) var language: AppLanguage?
    public private(set) var phase: Phase = .done
    /// The text so far, in Markdown.
    public private(set) var text = ""

    @ObservationIgnored private let model: any ExplanationModel
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var report: ErrorReport?

    public init(model: any ExplanationModel) {
        self.model = model
    }

    /// The app's one: `-explain` swaps the Mac's model for a fake one in this run.
    public static func forLaunch(_ option: String?) -> ErrorExplainer {
        ErrorExplainer(model: ScriptedExplanationModel(launch: option) ?? SystemExplanationModel())
    }

    /// Does the button show? It only doesn't show on a Mac that is never going to have the model.
    /// Read on every draw: someone who turns on Apple Intelligence with the app open sees the
    /// button without reopening.
    public func offers(in language: AppLanguage) -> Bool {
        model.availability(in: language) != .ineligible
    }

    public func isOpen(_ key: String, in language: AppLanguage) -> Bool {
        self.key == key && self.language == language
    }

    public func toggle(_ report: ErrorReport, key: String, language: AppLanguage) {
        if isOpen(key, in: language) { close() } else { explain(report, key: key, language: language) }
    }

    public func explain(_ report: ErrorReport, key: String, language: AppLanguage) {
        task?.cancel()
        task = nil
        self.key = key
        self.language = language
        self.report = report
        text = ""
        // Availability changes while the app is open (the model finishes downloading): read on every request.
        switch model.availability(in: language) {
        case .available: break
        case .ineligible: return phase = .problem(.failed)
        case .unavailable(let problem): return phase = .problem(problem)
        }
        phase = .generating
        let stream = model.stream(instructions: ExplainPrompt.instructions(for: report.course, in: language),
                                  prompt: ExplainPrompt.prompt(for: report, in: language), language: language)
        let model = model
        task = Task { [weak self] in
            do {
                for try await partial in stream {
                    guard !Task.isCancelled else { return }
                    self?.text = partial
                }
                guard !Task.isCancelled else { return }
                self?.phase = .done
            } catch {
                guard !Task.isCancelled else { return }
                self?.phase = .problem(model.problem(for: error))
            }
        }
    }

    /// Requests again what is open: "Try Again" and "Explain Again".
    public func retry() {
        guard let report, let key, let language else { return }
        explain(report, key: key, language: language)
    }

    public func stop() {
        guard phase == .generating else { return }
        task?.cancel()
        task = nil
        phase = .stopped
    }

    public func close() {
        task?.cancel()
        task = nil
        key = nil
        language = nil
        report = nil
        text = ""
        phase = .done
    }

    /// Closes the explanation if it belongs to a screen that is gone or a run that has passed.
    public func close(scope: String) {
        if let key, key.hasPrefix(scope + "/") { close() }
    }
}
