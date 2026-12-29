import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// A figura de "Módulos".
enum ModuleFigures: String, FigureGroup {
    case tree = "module-tree"

    var body: some View { ModuleTreeFigure() }
}

/// Os módulos do restaurante e quem enxerga o quê, pela regra: um item privado é visto do módulo que o
/// declara e dos que estão dentro dele. O teste compara com o rustc.
nonisolated struct ModuleMap {
    struct Item: Hashable {
        /// Do crate até o item: `["restaurante", "salao", "mesas"]`.
        let path: [String]
        let isPublic: Bool
        let isModule: Bool

        var name: String { path.last ?? "crate" }
        var parent: [String] { Array(path.dropLast()) }
    }

    enum Sight: Equatable {
        /// Como se escreve dali, e a partir da raiz.
        case visible(short: String, full: String)
        /// O primeiro item do caminho que não abre.
        case blocked(Item)
    }

    let items: [Item]

    init(_ lang: AppLanguage) {
        let place = lang.t("restaurant", "restaurante"), kitchen = lang.t("kitchen", "cozinha"), hall = lang.t("dining_room", "salao")
        items = [
            Item(path: [place], isPublic: false, isModule: true),
            Item(path: [place, lang.t("open", "abrir")], isPublic: true, isModule: false),
            Item(path: [place, lang.t("name", "nome")], isPublic: false, isModule: false),
            Item(path: [place, kitchen], isPublic: false, isModule: true),
            Item(path: [place, kitchen, lang.t("light", "acender")], isPublic: true, isModule: false),
            Item(path: [place, hall], isPublic: true, isModule: true),
            Item(path: [place, hall, lang.t("set_up", "arrumar")], isPublic: true, isModule: false),
            Item(path: [place, hall, lang.t("tables", "mesas")], isPublic: true, isModule: false),
        ]
    }

    var functions: [Item] { items.filter { !$0.isModule } }
    /// Os módulos de onde se pode olhar; a lista vazia é a raiz.
    var viewers: [[String]] { [[]] + items.filter(\.isModule).map(\.path) }

    func sight(of item: Item, from module: [String]) -> Sight {
        for length in 1...item.path.count {
            guard let step = items.first(where: { $0.path == Array(item.path.prefix(length)) }) else { continue }
            if !step.isPublic, !module.starts(with: step.parent) { return .blocked(step) }
        }
        let shared = zip(module, item.parent).prefix { $0 == $1 }.count
        let short = Array(repeating: "super", count: module.count - shared) + item.path.dropFirst(shared)
        return .visible(short: short.joined(separator: "::"), full: (["crate"] + item.path).joined(separator: "::"))
    }

    static func error(_ blocked: Item) -> String { "error[E0603]: \(blocked.isModule ? "module" : "function") `\(blocked.name)` is private" }
}

private struct ModuleTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var viewer = 0
    @State private var picked = 1

    private var map: ModuleMap { ModuleMap(lang) }
    private var module: [String] { map.viewers[viewer] }

    var body: some View {
        let map = map, item = map.functions[picked], sight = map.sight(of: item, from: module)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Look from", "Olhar de"), selection: $viewer, options: Array(map.viewers.enumerated()).map { ($0.offset, $0.element.last ?? "main") })
            box(nil) {
                HStack(spacing: 8) { CodeLabel("fn main()", color: Theme.secondary, size: 12) }.frame(maxWidth: .infinity, alignment: .leading)
                box(map.items[0]) {
                    FlowLayout(spacing: 8) {
                        function(map.functions[0])
                        function(map.functions[1])
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 10) { inner }.fixedSize(horizontal: false, vertical: true)
                        VStack(spacing: 10) { inner }
                    }
                }
            }
            .frame(maxWidth: 460 * scale.figureScale)
            .moves(viewer, .smooth(duration: 0.35))
            .moves(picked, .smooth(duration: 0.25))
            FlowLayout(spacing: 12) {
                HStack(spacing: 5) { eye; FigureNote(lang.t("where you look from", "de onde você olha")) }.fixedSize()
                ColorKey(lang.t("in sight", "à vista"), RustInk.data)
                HStack(spacing: 5) { padlock; FigureNote(lang.t("private", "privado")) }.fixedSize()
            }
            answer(sight)
            FigureNote(note(item, sight), reserving: map.functions.flatMap { item in map.viewers.map { note(item, map.sight(of: item, from: $0)) } }, lines: .center).frame(maxWidth: 560)
        }
    }

    @ViewBuilder private var inner: some View {
        box(map.items[3]) { function(map.functions[2]) }
        box(map.items[5]) {
            function(map.functions[3])
            function(map.functions[4])
        }
    }

    private var eye: some View { icon("eye.fill", RustInk.tag) }
    private var padlock: some View { icon("lock.fill", Theme.secondary) }

    private func icon(_ name: String, _ tint: Color) -> some View {
        Image(systemName: name).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).accessibilityHidden(true)
    }

    /// Um módulo com o que há dentro; sem item, o crate.
    private func box(_ item: ModuleMap.Item?, @ViewBuilder content: () -> some View) -> some View {
        let here = (item?.path ?? []) == module
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                CodeLabel(item.map { ($0.isPublic ? "pub mod " : "mod ") + $0.name } ?? "crate", color: here ? RustInk.tag : Theme.secondary, size: 12, strong: here)
                if let item, !item.isPublic { padlock }
                if here { eye.transition(.scale.combined(with: .opacity)) }
            }
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .inkBox(here ? RustInk.tag : Theme.tertiary, lit: here)
    }

    private func function(_ item: ModuleMap.Item) -> some View {
        let index = map.functions.firstIndex(of: item) ?? 0
        let isVisible = if case .visible = map.sight(of: item, from: module) { true } else { false }
        return Button { picked = index } label: {
            HStack(spacing: 5) {
                CodeLabel(item.isPublic ? "pub fn " + item.name : "fn " + item.name, color: isVisible ? Theme.text : Theme.tertiary, size: 12, strong: picked == index)
                if !item.isPublic { padlock }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .inkBox(isVisible ? RustInk.data : Theme.tertiary, lit: isVisible, dashed: !isVisible)
            .overlay { if picked == index { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(isVisible ? RustInk.data : Theme.fail, lineWidth: 2) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.name)
        .accessibilityValue(isVisible ? lang.t("in sight", "à vista") : lang.t("out of sight", "fora da vista"))
        .accessibilityAddTraits(picked == index ? .isSelected : [])
    }

    private func answer(_ sight: ModuleMap.Sight) -> some View {
        let (text, tint): (String, Color) = switch sight {
        case .visible(let short, _): (short + "()", Theme.pass)
        case .blocked(let item): (ModuleMap.error(item), Theme.fail)
        }
        return CodeLabel(text, color: tint, size: 12.5, strong: true)
            .contentTransition(.opacity)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .inkBox(tint)
    }

    private func note(_ item: ModuleMap.Item, _ sight: ModuleMap.Sight) -> String {
        switch sight {
        case .visible(_, let full):
            return item.isPublic
                ? lang.t("Every step of the path opens. The whole path, `\(full)`, works too.", "Cada passo do caminho se abre. O caminho inteiro, `\(full)`, também serve.")
                : lang.t("`\(item.name)` is private, but it is in sight from here: private means \"this module and the ones inside it\".", "`\(item.name)` é privada, mas daqui se vê: privado quer dizer \"deste módulo e dos de dentro\".")
        case .blocked(let blocked):
            return blocked == item
                ? lang.t("`\(item.name)` has no `pub`, and you are outside `\(item.parent.last ?? "")`.", "`\(item.name)` não tem `pub`, e você está fora de `\(item.parent.last ?? "")`.")
                : lang.t("`\(item.name)` is public, but the path stops earlier: `\(blocked.name)` has no `pub`.", "`\(item.name)` é pública, mas o caminho para antes: `\(blocked.name)` não tem `pub`.")
        }
    }
}
