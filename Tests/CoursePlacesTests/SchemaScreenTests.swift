import AppKit
import LearnCore
import LearnUI
import SQLCore
import SwiftUI
import Testing
@testable import SQLUI

/// O Esquema da loja na janela mínima: um seletor com a largura do título de capítulo mais comprido empurrava
/// a página inteira para baixo da barra lateral.
@MainActor @Suite(.serialized) struct SchemaScreenTests {
    /// Um banco com o que a tela mostra: a loja em miniatura, e um schema de capítulo.
    private static let tables = """
        CREATE TABLE clientes (id int PRIMARY KEY, nome text NOT NULL, email text NOT NULL UNIQUE, cidade text, uf char(2), indicado_por int REFERENCES clientes, criado_em timestamptz DEFAULT now());
        CREATE TABLE pedidos (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, cliente_id int NOT NULL REFERENCES clientes, criado_em timestamptz NOT NULL DEFAULT now(), status text NOT NULL CHECK (status IN ('pendente', 'pago', 'enviado', 'entregue', 'cancelado')));
        CREATE TABLE produtos (id int PRIMARY KEY, nome text NOT NULL, preco numeric(10,2) NOT NULL);
        CREATE TABLE itens_pedido (pedido_id int REFERENCES pedidos, produto_id int REFERENCES produtos, quantidade int NOT NULL CHECK (quantidade > 0), PRIMARY KEY (pedido_id, produto_id));
        CREATE TABLE minha (id int PRIMARY KEY);
        INSERT INTO minha VALUES (7);
        CREATE SCHEMA c05;
        CREATE TABLE c05.contas_g (id int PRIMARY KEY, nome text);
        CREATE TABLE c05.eventos_g (id int PRIMARY KEY, conta_id int NOT NULL REFERENCES c05.contas_g, cliente_id int REFERENCES public.clientes);
        """

    @Test func thePageFitsAndTheDiagramFollowsTheSchema() async throws {
        let root = URL(fileURLWithPath: "/tmp/lt-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let server = try PostgresServer(root: root, port: 54316)
        try server.start()
        defer { server.stop() }
        let connection = try server.connect(database: "postgres")
        _ = try connection.execNow(Self.tables)
        let folder = ProcessInfo.processInfo.environment["FIGURES"].map { URL(fileURLWithPath: $0) }

        for language in AppLanguage.allCases {
            let app = try SQLUI.CourseModel(language: language, launchTest: "nenhum", study: .none(.sql))
            defer { withExtendedLifetime(app) {} }
            for schema in ["public", "c05"] {
                app.schemaBrowser.show(schema)
                let reading = try SchemaBrowser.Reading(connection, schema: schema)
                app.schemaBrowser.take(reading)
                let names = schema == "public" ? ["clientes", "itens_pedido", "minha", "pedidos", "produtos"] : ["contas_g", "eventos_g"]
                #expect(reading.tables.map(\.name).sorted() == names)
                #expect(reading.diagram.tables.filter { $0.rows != nil }.map(\.name).sorted() == names)
                app.schemaBrowser.selection = schema == "public" ? "minha" : "eventos_g"
                for tab in SchemaBrowser.Tab.allCases {
                    app.schemaBrowser.tab = tab
                    for (width, scale) in [(460, 1), (460, 1.5), (460, 2), (900, 1)] as [(CGFloat, CGFloat)] {
                        let host = NSHostingView(rootView: SchemaView().figureControls(from: .regular).frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity).measuresPane().environment(app)
                            .environment(\.appLanguage, language).environment(\.textScale, scale))
                        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: width, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
                        window.isReleasedWhenClosed = false
                        window.contentView = host
                        window.orderBack(nil)
                        defer { window.contentView = nil; window.close() }
                        // Abre larga e encolhe, como a janela de quem usa: o arranjo largo não pode ficar preso.
                        for opened in [900, width] {
                            window.setContentSize(NSSize(width: opened, height: 900))
                            for _ in 0..<5 {
                                host.layoutSubtreeIfNeeded()
                                try await Task.sleep(for: .milliseconds(40))
                            }
                        }
                        let page = try #require(scrolls(host).first?.documentView).frame.width
                        #expect(page <= width + 0.5, "\(schema), \(tab), \(width) pt a \(scale)×: a página pede \(page) pt")
                        if let folder, let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                            host.cacheDisplay(in: host.bounds, to: image)
                            try image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "schema-\(schema)-\(tab)-\(language.rawValue)-\(Int(width))-\(scale).png"))
                        }
                    }
                }
            }
        }
    }

    /// A barra do Editor de consultas pedia mais que a coluna, e saía cortada dos dois lados.
    @Test func theQueryEditorFitsTheSmallestColumn() async throws {
        // Sem isto o SwiftUI não monta a árvore de acessibilidade, que diz onde está cada botão.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let folder = ProcessInfo.processInfo.environment["FIGURES"].map { URL(fileURLWithPath: $0) }
        for language in AppLanguage.allCases {
            let app = try SQLUI.CourseModel(language: language, launchTest: "nenhum", study: .none(.sql))
            defer { withExtendedLifetime(app) {} }
            for scale in [1, 1.3, 1.5, 2] as [CGFloat] {
                let view = QueryEditorView().environment(app).environment(\.appLanguage, language).environment(\.textScale, scale).environment(\.accessibilityEnabled, true)
                let host = NSHostingView(rootView: view.frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity))
                let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 460, height: 680), styleMask: .borderless, backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.contentView = host
                window.setContentSize(NSSize(width: 460, height: 680))
                window.orderBack(nil)
                defer { window.contentView = nil; window.close() }
                for _ in 0..<5 {
                    host.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(40))
                }
                let controls = controls(host)
                #expect(controls.count == 3, "a transação, o Explicar e o Executar")
                for control in controls {
                    #expect(control.minX >= -6000.5 && control.maxX <= -5539.5, "\(language), \(scale)×: um botão vai de \(control.minX + 6000) a \(control.maxX + 6000)")
                }
                if let folder, let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: image)
                    try image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "editor-\(language.rawValue)-\(scale).png"))
                }
            }
        }
    }

    /// Onde está cada botão e cada seletor, na tela do Mac.
    private func controls(_ node: Any) -> [NSRect] {
        let node = node as AnyObject
        let role = node.accessibilityRole?() as NSAccessibility.Role?
        if role == .scrollArea { return [] }
        if let role, [.button, .radioButton, .popUpButton, .menuButton].contains(role) { return [node.accessibilityFrame?() as NSRect?].compactMap { $0 } }
        return (node.accessibilityChildren?() ?? []).flatMap(controls)
    }

    private func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
}
