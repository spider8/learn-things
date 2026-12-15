import AppKit

/// Fecha o app e o abre de novo, para o que só é carregado na abertura (a libpq do SQL).
public enum AppRelaunch {
    /// Um shell à parte espera este processo terminar, depois que cada curso guardou o progresso
    /// no `applicationShouldTerminate`, e abre o app outra vez.
    @MainActor public static func relaunch() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "while /bin/kill -0 \(pid) 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$0\"",
                          Bundle.main.bundlePath]
        guard (try? task.run()) != nil else { return }
        NSApp.terminate(nil)
    }
}
