import AppKit
import Foundation
import LearnCore
import SwiftUI
import Synchronization
import Testing
@testable import SQLCore
@testable import SQLUI

/// A volta ao curso de SQL. Cada uma recomeçava do "Iniciando o PostgreSQL", com o servidor pronto: por 1,2 s o Testar
/// ficava apagado e o ⌘↩ era recusado. Um servidor próprio, numa pasta temporária.
@MainActor
@Suite(.enabled(if: PostgresServer.candidates.contains { FileManager.default.isExecutableFile(atPath: $0 + "/postgres") }))
struct SQLReturnTests {
    @Test(.timeLimit(.minutes(2))) func theServerIsStillReadyOnTheWayBack() async throws {
        // Curto: o caminho de um socket Unix tem no máximo 103 bytes.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lt-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let server = try PostgresServer(root: root, port: 54315)
        defer { server.stop() }
        let json = #"{"bootstrap":"SELECT 1","seed":"CREATE TABLE t (a int)","extensions":[],"setups":{},"schema":[]}"#
        let info = try JSONDecoder().decode(DatabaseInfo.self, from: Data(json.utf8))
        let db = DatabaseService(info: info, language: .pt) { server }
        let app = try CourseModel(language: .pt, launchTest: "nenhum", study: .none(.sql), db: db)
        let host = SQLHost(app: app, navigator: Navigator(start: .editor, goReplacesAnchor: true), startsServer: true)
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1000, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        func open() { window.contentView = NSHostingView(rootView: host.view(of: .screen).environment(\.appLanguage, .pt)); window.orderFrontRegardless() }
        func leave() async throws { window.contentView = NSView(); try await Task.sleep(for: .milliseconds(200)) }
        func ready() async throws { while !db.isReady { try await Task.sleep(for: .milliseconds(20)) } }

        open()
        try await ready()
        try await db.run(QueryTicket(), in: .editor) { _ = try $0.execNow("SET work_mem = '77MB'") }

        try await leave()
        let changes = Mutex(0)
        withObservationTracking { _ = db.status } onChange: { changes.withLock { $0 += 1 } }
        open()
        try await Task.sleep(for: .seconds(1))
        #expect(changes.withLock { $0 } == 0, "a volta mexeu no estado: \(db.status)")
        try await ready()
        #expect(try await db.run(QueryTicket(), in: .editor) { try $0.execNow("SHOW work_mem").result.rows } == [["77MB"]], "a sessão do Editor continua")

        try await leave()
        server.stop()
        open()
        while db.isReady { try await Task.sleep(for: .milliseconds(5)) }
        try await ready()
        #expect(try await db.run(QueryTicket(), in: .editor) { try $0.execNow("SELECT count(*) FROM t").result.rows } == [["0"]])
        #expect(try await db.grade { try $0.execNow("SELECT count(*) FROM t").result.rows } == [["0"]])

        // O servidor voltou sozinho, mas as sessões de antes não.
        try await leave()
        server.stop()
        try server.start()
        open()
        while db.isReady { try await Task.sleep(for: .milliseconds(5)) }
        try await ready()
        #expect(try await db.run(QueryTicket(), in: .editor) { try $0.execNow("SELECT count(*) FROM t").result.rows } == [["0"]])
        await db.shutdown()
    }
}
