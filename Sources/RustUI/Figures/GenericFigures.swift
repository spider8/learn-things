import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Genéricos e traits".
enum GenericFigures: String, FigureGroup {
    case copies = "monomorphization"
    case convert = "question-from"

    var body: some View {
        switch self {
        case .copies: CopiesFigure()
        case .convert: ConvertFigure()
        }
    }
}

// MARK: - Uma cópia por tipo

/// As chamadas de uma função genérica e as cópias que o compilador gera. O teste procura as cópias no
/// executável.
nonisolated struct GenericCopies {
    struct Call {
        let argument: String
        let type: String
        /// Os bytes de um item da lista.
        let size: Int
        let result: String
    }

    let name: String
    let calls: [Call]

    init(_ lang: AppLanguage) {
        name = lang.t("largest", "maior")
        calls = [
            Call(argument: "&[34, 50, 25]", type: "i32", size: 4, result: "50"),
            Call(argument: "&[7, 9, 4]", type: "i32", size: 4, result: "9"),
            Call(argument: "&['y', 'm', 'q']", type: "char", size: 4, result: "y"),
            Call(argument: lang.t("&[\"pear\", \"kiwi\"]", "&[\"pera\", \"uva\"]"), type: "&str", size: 16, result: lang.t("pear", "uva")),
        ]
    }

    func copies(_ on: Set<Int>) -> [String] {
        on.sorted().map { calls[$0].type }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
}

private struct CopiesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var on: Set<Int> = [0]

    private var generic: GenericCopies { GenericCopies(lang) }

    var body: some View {
        VStack(spacing: 14) {
            CodeLabel("fn \(generic.name)<T: PartialOrd>(…)", size: 13, strong: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .inkBox(RustInk.tag)
            WithWidth { board(min($0, 600 * scale.figureScale)) }.moves(on, .smooth(duration: 0.4))
            HStack(spacing: 10) {
                ValueChip(name: lang.t("calls", "chamadas"), value: "\(on.count)", tint: RustInk.data)
                ValueChip(name: lang.t("copies in the executable", "cópias no executável"), value: "\(generic.copies(on).count)", tint: RustInk.second)
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let copies = generic.copies(on), all = ["i32", "char", "&str"]
        let row = 46 * s, left = min(width * 0.5, 250 * s), gap = 34 * s
        let right = width - left - gap
        func callY(_ index: Int) -> CGFloat { CGFloat(index) * row + row / 2 }
        func copyY(_ type: String) -> CGFloat { row * 4 * (CGFloat(all.firstIndex(of: type) ?? 0) + 0.5) / 3 }
        return VStack(spacing: 6) {
            HStack(spacing: gap) {
                LabelText(lang.t("Your calls", "Suas chamadas")).frame(width: left, alignment: .leading)
                LabelText(lang.t("The executable", "O executável")).frame(width: right, alignment: .leading)
            }
            PinBoard(width, row * 4) {
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).fill(Theme.fill)
                    .pin(CGRect(x: left + gap - 8, y: 0, width: right + 8, height: row * 4))
                ForEach(generic.calls.indices, id: \.self) { index in
                    let call = generic.calls[index], isOn = on.contains(index)
                    PointerArrow(from: CGPoint(x: left + 2, y: callY(index)), to: CGPoint(x: left + gap - 3, y: copyY(call.type)), bend: gap * 0.5)
                        .stroke(RustInk.second, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        .opacity(isOn ? 1 : 0)
                        .pin(CGRect(x: 0, y: 0, width: width, height: row * 4))
                    Button { on.formSymmetricDifference([index]) } label: {
                        HStack(spacing: 7) {
                            Image(systemName: isOn ? "checkmark.square.fill" : "square")
                                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                                .foregroundStyle(isOn ? RustInk.data : Theme.tertiary)
                            VStack(alignment: .leading, spacing: 1) {
                                CodeLabel(call.argument, color: isOn ? Theme.text : Theme.secondary, size: 11.5, strong: isOn)
                                SmallLabel(lang.t("gives \(call.result)", "dá \(call.result)"))
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .frame(width: left, height: row - 7)
                        .inkBox(isOn ? RustInk.data : Theme.tertiary, lit: isOn)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(generic.name)(\(call.argument))")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .pin(0, callY(index), .leading)
                }
                ForEach(copies, id: \.self) { type in
                    VStack(alignment: .leading, spacing: 2) {
                        CodeLabel("\(generic.name)::<\(type)>", color: RustInk.second, size: 12, strong: true)
                        SmallLabel(lang.t("\(size(type))-byte items", "itens de \(lang.many(size(type), "byte", "bytes", "byte", "bytes"))"))
                    }
                    .padding(.horizontal, 9)
                    .frame(width: right - 8, height: row, alignment: .leading)
                    .inkBox(RustInk.second)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                    .pin(left + gap, copyY(type), .leading)
                }
            }
        }
    }

    private func size(_ type: String) -> Int { generic.calls.first { $0.type == type }?.size ?? 0 }

    private var note: String {
        if on.isEmpty { return notes[0] }
        return on.isSuperset(of: [0, 1]) ? notes[2] : on.count == 1 ? notes[1] : notes[3]
    }

    private var notes: [String] {
        [
            lang.t("Nobody calls it, and nothing of it goes into the executable.", "Ninguém a chama, e nada dela vai para o executável."),
            lang.t("One type used, one copy, with `T` already swapped for it. Turn on another call.", "Um tipo usado, uma cópia, já com o `T` trocado por ele. Ligue outra chamada."),
            lang.t("Two calls with `i32` share the same copy: it is one per type, not one per call.", "Duas chamadas com `i32` dividem a mesma cópia: é uma por tipo, e não uma por chamada."),
            lang.t("Each copy knows the size of its item and how to compare it, so nothing has to be found out at run time.", "Cada cópia sabe o tamanho do seu item e como compará-lo, e nada precisa ser descoberto ao rodar."),
        ]
    }
}

// MARK: - O ? passa por From

/// O que o `?` faz com o erro, conforme o tipo de erro que a função devolve.
nonisolated struct ErrorConversion {
    enum Target: CaseIterable { case same, own, any }

    let target: Target
    /// Há um `impl From<ParseIntError>` para o erro do programa.
    let hasImpl: Bool
    let lang: AppLanguage

    var own: String { lang.t("AgeError", "ErroDeIdade") }

    var type: String {
        switch target {
        case .same: "ParseIntError"
        case .own: own
        case .any: "Box<dyn Error>"
        }
    }

    var works: Bool { target != .own || hasImpl }
    static let error = "error[E0277]: `?` couldn't convert the error to "

    var program: String {
        let variant = lang.t("NotANumber", "NaoNumero")
        let conversion = hasImpl ? "\nimpl From<ParseIntError> for \(own) {\n    fn from(e: ParseIntError) -> Self { \(own)::\(variant)(e) }\n}\n" : ""
        return """
        #![allow(dead_code, unused_imports)]
        use std::{error::Error, num::ParseIntError};

        #[derive(Debug)]
        enum \(own) {
            \(variant)(ParseIntError),
        }
        \(conversion)
        fn f(s: &str) -> Result<i32, \(type)> {
            let n = s.parse::<i32>()?;
            Ok(n)
        }

        fn main() {
            println!("{:?}", f("x"));
        }
        """
    }

    /// O que o `Err` leva depois da conversão.
    var result: String {
        switch target {
        case .same, .any: "ParseIntError"
        case .own: "\(lang.t("NotANumber", "NaoNumero"))(ParseIntError)"
        }
    }
}

private struct ConvertFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var target = ErrorConversion.Target.own
    @State private var hasImpl = true

    var body: some View {
        let conversion = ErrorConversion(target: target, hasImpl: hasImpl, lang: lang)
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                FigureNote(lang.t("the function returns `Result<i32, …>` with", "a função devolve `Result<i32, …>` com"))
                FigurePicker(label: lang.t("Error type of the function", "Tipo de erro da função"), selection: $target, options: [
                    (.own, conversion.own), (.same, "ParseIntError"), (.any, "Box<dyn Error>"),
                ])
            }
            FigureSwitch("`impl From<ParseIntError> for \(conversion.own)`", isOn: $hasImpl).disabled(target != .own).opacity(target == .own ? 1 : 0.45)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { boxes(conversion, down: false) }
                VStack(spacing: 8) { boxes(conversion, down: true) }
            }
            .moves(target)
            .moves(hasImpl)
            RustcSays(answer(conversion), reserving: [answer(ErrorConversion(target: .own, hasImpl: false, lang: lang))])
            FigureNote(note(conversion), reserving: ErrorConversion.Target.allCases.flatMap { target in [true, false].map { note(ErrorConversion(target: target, hasImpl: $0, lang: lang)) } }, lines: .center)
                .frame(maxWidth: 560)
        }
    }

    @ViewBuilder private func boxes(_ conversion: ErrorConversion, down: Bool) -> some View {
        stage(lang.t("`parse` gives", "o `parse` dá"), "Err", "ParseIntError", RustInk.data)
        arrow(conversion.works, down: down)
        stage(lang.t("the `?` calls", "o `?` chama"), "From::from", via(conversion), conversion.works ? RustInk.tag : Theme.fail)
        arrow(conversion.works, down: down)
        stage(lang.t("the function returns", "a função devolve"), "Err", conversion.works ? conversion.result : "–", conversion.works ? RustInk.second : Theme.tertiary, lit: conversion.works)
    }

    private func via(_ conversion: ErrorConversion) -> String {
        switch conversion.target {
        case .same: lang.t("gives back the same", "devolve o mesmo")
        case .own: conversion.works ? lang.t("your `impl`", "o seu `impl`") : lang.t("no `impl` found", "nenhum `impl`")
        case .any: lang.t("puts it in a `Box`", "guarda num `Box`")
        }
    }

    private func stage(_ title: String, _ head: String, _ value: String, _ tint: Color, lit: Bool = true) -> some View {
        VStack(spacing: 5) {
            FigureNote(title).fixedSize()
            VStack(spacing: 3) {
                CodeLabel(head, color: tint, size: 13, strong: true)
                if value.contains(" ") { FigureNote(value, color: Theme.text).fixedSize() } else { CodeLabel(value, size: 11) }
            }
            .frame(width: 186 * scale.figureScale, height: 50 * scale.figureScale)
            .inkBox(tint, lit: lit, dashed: !lit)
        }
        .accessibilityElement(children: .combine)
    }

    private func arrow(_ works: Bool, down: Bool) -> some View {
        Image(systemName: works ? (down ? "arrow.down" : "arrow.right") : "xmark")
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(works ? Theme.secondary : Theme.fail)
            .frame(width: 18 * scale.figureScale, height: 18 * scale.figureScale)
            .padding(.top, down ? 0 : 18 * scale.figureScale)
            .accessibilityHidden(true)
    }

    private func answer(_ conversion: ErrorConversion) -> RustcSays.Outcome {
        conversion.works ? .compiles(lang.t("It compiles.", "Compila.")) : .fails(ErrorConversion.error + "`\(conversion.own)`")
    }

    private func note(_ conversion: ErrorConversion) -> String {
        switch conversion.target {
        case .same: lang.t("The `?` calls `From::from` here too. The library has a `From<T>` for `T` itself, which returns the value untouched.",
                           "O `?` chama `From::from` aqui também. A biblioteca tem um `From<T>` para o próprio `T`, que devolve o valor intacto.")
        case .own where conversion.hasImpl: lang.t("The `impl` says how one error becomes the other, once, and every `?` in the program uses it.",
                                                   "O `impl` diz uma vez como um erro vira o outro, e todo `?` do programa o usa.")
        case .own: lang.t("With no `From`, the `?` does not know how to make one from the other. It does not guess the variant.",
                          "Sem o `From`, o `?` não sabe fazer um do outro. Ele não adivinha a variante.")
        case .any: lang.t("The library knows how to put any type with the `Error` trait in the `Box`: no `impl` of yours is needed.",
                          "A biblioteca sabe pôr no `Box` qualquer tipo que tenha a trait `Error`: não precisa de `impl` seu.")
        }
    }
}
