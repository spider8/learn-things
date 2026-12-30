import AppKit
import LearnCore
import LearnUI
import SwiftUI

@main
struct LearnThingsApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var library: Library
    @AppStorage(SettingsKey.textScale) private var textScale = 1.0
    @AppStorage(SettingsKey.showInspector) private var showInspector = true

    init() {
        // Sem abas automáticas: o app tem uma janela única.
        NSWindow.allowsAutomaticWindowTabbing = false
        // Sem a restauração de janelas do AppKit: o app já reabre no último curso e na última tela,
        // e um estado salvo por uma versão anterior "restaurava" uma janela que o SwiftUI não
        // reconhece, e o app abria sem janela nenhuma.
        UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true])
        let launch = LaunchOptions(defaults: .standard)
        // `-lang en|pt` vale também para os menus do sistema nesta execução, sem gravar nada.
        launch.language?.applyToSystemMenus()
        // `-appearance light`, `dark`, `light-hc` ou `dark-hc` na linha de comando, para conferir
        // as telas em cada aparência sem mexer nos Ajustes do Sistema. Sem ele, segue o sistema.
        let names: [String: NSAppearance.Name] = [
            "light": .aqua, "dark": .darkAqua,
            "light-hc": .accessibilityHighContrastAqua, "dark-hc": .accessibilityHighContrastDarkAqua,
        ]
        if let key = launch.appearance, let name = names[key] {
            NSApplication.shared.appearance = NSAppearance(named: name)
        }
        // `-window 1160x680` abre a janela num tamanho, para conferir o mínimo sem arrastar a borda.
        if let size = launch.windowSize { LaunchWindow.open(at: size) }
        _library = State(initialValue: Library(launch: launch))
    }

    var body: some Scene {
        // Com id fixo, a janela salva continua reconhecível depois de uma atualização: sem ele o
        // macOS pode "restaurar" uma janela que não existe e o app abrir sem janela nenhuma.
        WindowGroup("Learn Things", id: "main") {
            RootView()
                .environment(library)
                .environment(\.library, library.actions)
                .environment(\.appLanguage, library.language)
                .environment(\.locale, library.language.locale)
                .environment(\.errorExplainer, library.explainer)
                .onAppear { delegate.library = library }
                // Só a altura: a largura mínima sai das colunas de cada tela.
                .frame(minHeight: 680)
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands { commands }
    }

    @CommandsBuilder private var commands: some Commands {
        let lang = library.language
        let scalesText = library.host?.scalesText ?? true
        SidebarCommands()
        // Uma janela só: os cursos abertos e o PostgreSQL do SQL pertencem ao app, e uma segunda
        // janela dividiria o mesmo estado sem saber da outra.
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .importExport) {
            Button(lang.t("Export Bookmarks and Notes…", "Exportar marcadores e notas…")) { NotesExporter.run(library) }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(library.notes.pages.isEmpty)
        }
        CommandGroup(after: .appInfo) {
            if let course = library.current {
                Button(lang.t("Reset Progress in ", "Zerar o progresso de ") + course.title(lang) + "…") {
                    library.host?.requestReset()
                }
                .disabled(library.showsVimHelp)
            }
        }
        // Com a folha do vim aberta, a busca ou outra tela abririam atrás dela.
        CommandMenu(lang.t("Course", "Curso")) {
            courseItems
        }
        CourseCommands(library: library)
        ScreenCommands(library: library)
        CommandMenu(lang.t("Language", "Idioma")) {
            Picker(lang.t("Language", "Idioma"), selection: Binding(get: { library.language }, set: { library.setLanguage($0) })) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            if library.language != library.menuLanguage {
                Divider()
                Text(lang.t("The system menus change when the app reopens", "Os menus do sistema mudam quando o app reabrir"))
            }
        }
        InspectorAndTextCommands(
            language: lang,
            hasCourse: library.current != nil,
            scalesText: scalesText,
            showInspector: $showInspector,
            textScale: $textScale
        )
        CommandGroup(replacing: .help) {
            Button(lang.t("All Courses", "Todos os cursos")) { library.open(nil) }
                .disabled(library.showsVimHelp)
            Button(lang.t("Vim Mode Commands", "Comandos do modo vim")) { library.showsVimHelp = true }
            if let items = library.host?.helpItems() {
                Divider()
                ForEach(items) { item in
                    if item.startsGroup { Divider() }
                    switch item.action {
                    case .open(let url): Link(item.title, destination: url)
                    case .run(let run): Button(item.title) { run() }.disabled(library.showsVimHelp)
                    }
                }
            }
        }
    }

    private var courseItems: some View {
        let lang = library.language
        return Group {
            Button(lang.t("Back", "Voltar")) { library.goBack() }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .control])
                .disabled(library.actions.back == nil)
            Button(lang.t("Forward", "Avançar")) { library.goForward() }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .control])
                .disabled(library.actions.forward == nil)
            Divider()
            Button(lang.t("All Courses", "Todos os cursos")) { library.open(nil) }
                .keyboardShortcut("0", modifiers: [.command, .control])
            Button(lang.t("Review", "Revisão")) { library.show(.review) }
                .keyboardShortcut("r", modifiers: [.command, .control])
            Button(lang.t("History", "Histórico")) { library.show(.history) }
                .keyboardShortcut("h", modifiers: [.command, .control])
            Button(lang.t("Bookmarks and Notes", "Marcadores e notas")) { library.show(.notes) }
                .keyboardShortcut("b", modifiers: [.command, .control])
            Button(lang.t("Search…", "Buscar…")) { library.search.toggle() }
                .keyboardShortcut("k")
            Divider()
            let page = library.openPage
            Button(page.flatMap { library.notes.note($0.course, $0.route) }?.bookmarked == true
                   ? lang.t("Remove Bookmark", "Tirar marcador") : lang.t("Bookmark This Page", "Marcar esta tela")) {
                // A tela desta hora: o item só é redesenhado quando o menu abre, e o ⌘D marcaria a de antes.
                if let page = library.openPage { library.notes.toggleBookmark(page.course, page.route) }
            }
            .keyboardShortcut("d")
            .disabled(page == nil)
            Button(lang.t("Note…", "Anotação…")) { library.editingNote = true }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .disabled(page == nil)
            Divider()
            ForEach(Array(Courses.ids.enumerated()), id: \.element) { index, course in
                Toggle(course.title(lang), isOn: Binding(get: { library.current == course }, set: { _ in library.open(course) }))
                    .keyboardShortcut(index < 9 ? KeyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.command, .control]) : nil)
            }
        }
        .disabled(library.showsVimHelp)
    }
}

/// Editar ▸ Modo vim, que vale para os editores de código de todos os cursos.
private struct EditorCommands: Commands {
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    @AppStorage(SettingsKey.relativeLineNumbers) private var relativeLineNumbers = true
    let language: AppLanguage

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Divider()
            Toggle(language.t("Vim Mode", "Modo vim"), isOn: $vimMode)
                .keyboardShortcut("v", modifiers: [.command, .option])
            Toggle(language.t("Relative Line Numbers", "Numeração relativa"), isOn: $relativeLineNumbers)
                .disabled(!vimMode)
        }
    }
}

/// O menu do exercício, checkpoint, rascunho ou capítulo aberto. Fora deles os itens ficam desligados,
/// e um item desligado deixa o ⌘↩ passar para o editor da tela.
private struct ScreenCommands: Commands {
    let library: Library

    var body: some Commands {
        let menu = library.host?.screenMenu
        CommandMenu(menu?.title ?? library.t("Exercise", "Exercício")) {
            if let menu {
                MenuItems(menu: menu) { library.host?.screenMenu }
            } else {
                Button(library.t("Run Tests", "Testar")) {}
                    .keyboardShortcut(.run)
                    .disabled(true)
            }
            // Fora do `if` e sempre ligados: um item que muda com a tela só é trocado quando o menu
            // abre, e até lá o ⌘] andaria a partir da tela anterior, ou estaria desligado.
            if menu?.items.isEmpty != true { Divider() }
            step(.previous, library.t("Previous", "Anterior"), .previous)
            step(.next, library.t("Next", "Próximo"), .next)
        }
    }

    private func step(_ direction: CourseSteps.Direction, _ title: String, _ shortcut: KeyboardShortcut) -> some View {
        Button(title) { library.step(direction) }
            .keyboardShortcut(shortcut)
    }
}

/// Os menus próprios do curso aberto, se ele tiver. A barra de menus não aceita uma lista de
/// tamanho variável, por isso dois lugares fixos.
private struct CourseCommands: Commands {
    let library: Library

    var body: some Commands {
        let menus = library.host?.courseMenus(library.actions) ?? []
        if menus.count > 0 { menu(menus[0], at: 0) }
        if menus.count > 1 { menu(menus[1], at: 1) }
    }

    private func menu(_ menu: MenuContent, at index: Int) -> some Commands {
        CommandMenu(menu.title) {
            MenuItems(menu: menu) {
                let now = library.host?.courseMenus(library.actions) ?? []
                return now.indices.contains(index) ? now[index] : nil
            }
        }
    }
}

private struct MenuItems: View {
    let menu: MenuContent
    /// O menu na hora do clique ou do atalho (`MenuContent.current`).
    let now: @MainActor () -> MenuContent?

    var body: some View {
        ForEach(Array(menu.items.enumerated()), id: \.offset) { _, item in
            if item.startsGroup { Divider() }
            Button(item.title) { now()?.current(item)?.action() }
                .keyboardShortcut(item.shortcut)
                .disabled(!item.enabled)
        }
    }
}

/// Antes de sair, cada curso aberto fecha o que precisa. Se algo travar, o app sai mesmo assim
/// depois de 3 s.
final class AppDelegate: NSObject, NSApplicationDelegate {
    var library: Library?
    private var cleanCopy: CleanCopy?

    func applicationDidFinishLaunching(_ notification: Notification) { cleanCopy = CleanCopy() }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let library else { return .terminateNow }
        var replied = false
        let reply = {
            guard !replied else { return }
            replied = true
            sender.reply(toApplicationShouldTerminate: true)
        }
        Task { @MainActor in
            await library.prepareToQuit()
            reply()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { MainActor.assumeIsolated { reply() } }
        return .terminateLater
    }
}

/// O tamanho pedido por `-window`, aplicado à primeira janela que aparecer.
@MainActor
private enum LaunchWindow {
    private static var pending: NSSize?
    private static var observer: (any NSObjectProtocol)?

    static func open(at size: NSSize) {
        pending = size
        // Na primeira atualização da janela, e não quando ela vira a principal: aberto em segundo
        // plano (`open -g`), o app nunca recebe esse aviso. O aviso chega a cada atualização de
        // qualquer janela, por isso o observador sai assim que a janela ganha o tamanho.
        observer = NotificationCenter.default.addObserver(forName: NSWindow.didUpdateNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? NSWindow else { return }
            Task { @MainActor in
                guard let size = pending, window.canBecomeMain else { return }
                pending = nil
                if let observer { NotificationCenter.default.removeObserver(observer) }
                observer = nil
                let least = window.contentMinSize
                window.setContentSize(NSSize(width: max(size.width, least.width), height: max(size.height, least.height)))
            }
        }
    }
}

/// Comandos de Visualizar: painel da direita e escala de texto.
private struct InspectorAndTextCommands: Commands {
    let language: AppLanguage
    let hasCourse: Bool
    let scalesText: Bool
    @Binding var showInspector: Bool
    @Binding var textScale: Double

    var body: some Commands {
        EditorCommands(language: language)
        CommandGroup(after: .sidebar) {
            Button(showInspector ? language.t("Hide Inspector", "Ocultar o Painel") : language.t("Show Inspector", "Mostrar o Painel")) {
                showInspector.toggle()
            }
            .keyboardShortcut("0", modifiers: [.command, .option])
            .disabled(!hasCourse)
            Divider()
            Button(language.t("Larger Text", "Aumentar o texto")) { textScale = TextScale.step(textScale, by: 1) }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(!scalesText || textScale >= TextScale.steps.last!)
            Button(language.t("Smaller Text", "Diminuir o texto")) { textScale = TextScale.step(textScale, by: -1) }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!scalesText || textScale <= TextScale.steps.first!)
            Button(language.t("Actual Text Size", "Tamanho original do texto")) { textScale = 1 }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(!scalesText || textScale == 1)
        }
    }
}

/// O que a janela mostra: as Boas-vindas com todos os cursos, ou o curso aberto inteiro.
struct RootView: View {
    @Environment(Library.self) private var library
    @AppStorage(SettingsKey.textScale) private var textScale = 1.0
    @State private var window = CGSize.zero

    var body: some View {
        @Bindable var library = library
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { window = $0 }
            .toolbar { historyButtons }
            .onChange(of: library.place, initial: true) { library.placeChanged() }
            .sheet(isPresented: $library.showsVimHelp) {
                VimHelpSheet(language: library.language, scale: library.host?.scalesText ?? true ? textScale : 1, window: window)
            }
            .overlay(alignment: .top) {
                if library.search.isPresented {
                    GeometryReader { window in
                        ZStack(alignment: .top) {
                            // Um clique fora do painel o fecha, como no Abrir rapidamente do Xcode.
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { library.search.dismiss() }
                            SearchPanel(window: window.size)
                                .padding(.top, 12)
                                .padding(.horizontal, 20)
                        }
                    }
                }
            }
    }

    /// O Voltar de toda tela do app, antes do que cada uma põe na barra. O Avançar só aparece com
    /// aonde ir: a barra de um exercício não tem largura para um botão quase sempre desligado.
    @ToolbarContentBuilder private var historyButtons: some ToolbarContent {
        let actions = library.actions
        ToolbarItemGroup(placement: .navigation) {
            Button { library.goBack() } label: {
                Label(library.t("Back", "Voltar"), systemImage: "chevron.left")
            }
            .disabled(actions.back == nil)
            .help(actions.back.map { library.t("Back to \($0.title) (⌃⌘←)", "Voltar para \($0.title) (⌃⌘←)") } ?? library.t("Back", "Voltar"))
            if let forward = actions.forward {
                Button { library.goForward() } label: {
                    Label(library.t("Forward", "Avançar"), systemImage: "chevron.right")
                }
                .help(library.t("Forward to \(forward.title) (⌃⌘→)", "Avançar para \(forward.title) (⌃⌘→)"))
            }
        }
    }

    private var content: some View {
        let host = library.host
        // O ⌘+ fica desligado num curso que não escala o texto, mas a escala gravada em outro curso
        // chegaria ao editor de código dele.
        let scalesText = host?.scalesText ?? true
        return CourseWindow(host) { AnyView(LibraryView(part: $0)) }
            .toolbar {
                if let page = library.openPage {
                    ToolbarItem(placement: .primaryAction) {
                        NoteButton(course: page.course, route: page.route)
                    }
                }
            }
            .environment(\.textScale, scalesText ? textScale : 1)
            .environment(\.searchHighlight, library.highlightTerms)
            .environment(\.sectionMarks, library.sectionMarks)
            .environment(\.bookmarkedRoutes, host.map { library.notes.bookmarkedRoutes($0.course) } ?? [])
    }
}
