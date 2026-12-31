import Foundation

/// O arquivo JSON com o progresso de um curso. Grava com um pequeno atraso, para que digitar não
/// escreva no disco a cada tecla; `flush` grava na hora o que estiver esperando, e o curso o
/// chama ao trocar de idioma e quando o app vai fechar.
@MainActor
public final class ProgressFile<State: Codable> {
    public private(set) var url: URL
    private let course: CourseID?
    private var pending: State?
    private var timer: Task<Void, Never>?
    /// Chamado depois de cada gravação, com o que foi gravado.
    var didWrite: ((State) -> Void)?

    /// Com `course`, o código de antes dos nomes em inglês é trocado ao abrir (`CodeRenames`).
    public init(url: URL, course: CourseID? = nil) {
        self.url = url
        self.course = course
    }

    /// O arquivo de um curso num idioma. O português ficou com o nome de sempre,
    /// `progresso.json`, e o inglês é `progress-en.json`.
    nonisolated public static func url(for course: CourseID, language: AppLanguage) -> URL {
        LearnResources.supportDirectory(for: course).appendingPathComponent(language.t("progress-en.json", "progresso.json"))
    }

    /// O mesmo progresso no outro idioma, ao lado deste. Um arquivo com outro nome (o de `-test`)
    /// não tem par.
    nonisolated static func twin(of url: URL) -> URL? {
        let names = ["progresso.json": "progress-en.json", "progress-en.json": "progresso.json"]
        return names[url.lastPathComponent].map { url.deletingLastPathComponent().appendingPathComponent($0) }
    }

    /// O que está gravado, ou `nil` se ainda não há arquivo. Um arquivo que não decodifica é
    /// renomeado antes de o curso recomeçar do zero: a primeira gravação não apaga o progresso
    /// que alguém ainda pode recuperar à mão.
    public func load() -> State? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let state = try? JSONDecoder().decode(State.self, from: data) { return withEnglishNames(state, from: data) }
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "")
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }

    /// O português fica em `progresso.json`, e o SQL dos dois idiomas também. O arquivo como estava fica ao lado, em
    /// `progresso.before-english-names.json`.
    private func withEnglishNames(_ state: State, from data: Data) -> State {
        guard let course, url.lastPathComponent == "progresso.json", var old = state as? any RenamableProgress, !old.hasEnglishNames,
              let renames = CodeRenames(for: course) else { return state }
        var changed = false
        old.renameCode { code, item in
            let new = renames.rename(code, in: item)
            if new != code { changed = true }
            return new
        }
        old.hasEnglishNames = true
        guard let state = old as? State else { return state }
        let backup = url.deletingPathExtension().appendingPathExtension("before-english-names.json")
        if changed, !FileManager.default.fileExists(atPath: backup.path) { try? data.write(to: backup) }
        save(state)
        return state
    }

    public func save(_ state: State) {
        pending = state
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    public func flush() {
        timer?.cancel()
        timer = nil
        guard let state = pending else { return }
        pending = nil
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: url, options: .atomic)
            didWrite?(state)
        }
    }

    /// Grava no arquivo atual o que estiver esperando e passa a usar outro.
    public func move(to next: URL) {
        flush()
        url = next
    }
}
