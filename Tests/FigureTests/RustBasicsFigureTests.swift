import CodeCore
import CodeUI
import Foundation
import LearnCore
import RustCore
@testable import RustUI
import Testing

/// Os programas, as saídas, os erros e os bytes que as figuras de `primeiros-passos` a `traits-na-pratica`
/// mostram são os que o rustc instalado dá. Sem Rust na máquina, só roda o que não precisa dele.
private let toolchain = RustToolchain.candidates().first { FileManager.default.isExecutableFile(atPath: $0.path) }
    .map { RustToolchain(rustc: $0, version: "") }

private func rustc(_ code: String) async -> RunOutcome {
    await RustRunner(toolchain: toolchain!).run(Program(code: code, fileName: "main.rs", stdin: nil))
}

private func inMain(_ body: String, before: String = "") -> String { "\(before)\nfn main() {\n\(body)\n}\n" }

extension RunOutcome {
    fileprivate var output: String { process?.stdout ?? "" }
    /// `error[E0502]: cannot borrow …`, a primeira linha do primeiro erro.
    fileprivate var firstError: String? { diagnostics.first { $0.level == .error }.map { "error\($0.code.map { "[\($0)]" } ?? ""): \($0.message)" } }
    fileprivate var warnings: [String] { diagnostics.filter { $0.level == .warning }.map(\.message) }
}

/// Os programas têm o mesmo nome de função e de tipo que a figura escreve em cada idioma.
@Suite(.enabled(if: toolchain != nil)) struct RustBasicsFigureTests {
    // MARK: Primeiros passos, variáveis, tipos e laços

    @Test(arguments: AppLanguage.allCases) func pipelineVersions(_ lang: AppLanguage) async {
        for version in PipelineSteps.versions(lang) {
            let outcome = await rustc(version.source)
            if version.stage == 6 {
                #expect(outcome.output == version.answer)
            } else {
                #expect(outcome.firstError == version.answer)
                // Um delimitador tem duas linhas primárias, e a do `-->` é a que a figura marca.
                #expect(outcome.diagnostics.first { $0.level == .error }?.rendered.contains(".rs:\(version.line ?? 0):") == true)
            }
        }
    }

    @Test(arguments: AppLanguage.allCases) func anatomy(_ lang: AppLanguage) async {
        let rendered = await rustc(AnatomySteps.source(lang)).diagnostics.first?.rendered ?? ""
        for part in AnatomySteps.parts(lang) { #expect(rendered.contains(part), "\(part)\n---\n\(rendered)") }
    }

    @Test(arguments: AppLanguage.allCases) func shadowing(_ lang: AppLanguage) async {
        #expect(await rustc(inMain(ShadowSteps.shadowing)).output == ShadowSteps.shadowSteps.last!.output + "\n")
        let mutating = ShadowSteps.mutating(lang)
        #expect(await rustc(inMain(mutating)).firstError == "error[E0308]: mismatched types")
        #expect(await rustc(inMain(mutating.split(separator: "\n").dropLast().joined(separator: "\n"))).output == "6\n")
    }

    @Test func casts() async {
        var lines: [String] = [], expected: [Int] = []
        for target in CastSteps.Target.allCases {
            for value in CastSteps.integers {
                lines.append("println!(\"{}\", \(value)_i32 as \(target.rawValue));")
                expected.append(target.keeping(value))
            }
            for value in CastSteps.decimals {
                lines.append("println!(\"{}\", (\(CastSteps.code(value))) as \(target.rawValue));")
                expected.append(target.saturating(value))
            }
        }
        #expect(await rustc(inMain(lines.joined(separator: "\n").replacingOccurrences(of: "-1_i32", with: "(-1_i32)").replacingOccurrences(of: "-56_i32", with: "(-56_i32)")))
            .output == expected.map { "\($0)\n" }.joined())
    }

    @Test func overflow() async {
        let sums = [(200, 100), (200, 55), (255, 1), (0, 0), (255, 255)].map { OverflowSum(a: $0, b: $1) }
        let body = sums.map { "let (a, b): (u8, u8) = (\($0.a), \($0.b)); println!(\"{} {} {:?}\", a.wrapping_add(b), a.saturating_add(b), a.checked_add(b));" }
        #expect(await rustc(inMain(body.joined(separator: "\n"))).output
            == sums.map { "\($0.wrapping) \($0.saturating) \($0.checked.map { "Some(\($0))" } ?? "None")\n" }.joined())
    }

    @Test(arguments: AppLanguage.allCases) func blockValue(_ lang: AppLanguage) async {
        #expect(await rustc(inMain(BlockValueSteps.program(semicolon: false, lang))).output == "9\n")
        let failed = await rustc(inMain(BlockValueSteps.program(semicolon: true, lang)))
        #expect(failed.firstError == "error[E0308]: mismatched types")
        #expect(failed.diagnostics.first?.rendered.contains("expected `i32`, found `()`") == true)
    }

    @Test func ranges() async {
        let body = RangeChoice.allCases.map { "println!(\"{:?}\", (\($0.rawValue)).collect::<Vec<i32>>());" }
        #expect(await rustc(inMain(body.joined(separator: "\n"))).output == RangeChoice.allCases.map { "\($0.items)\n" }.joined())
    }

    @Test(arguments: AppLanguage.allCases) func labels(_ lang: AppLanguage) async {
        for labelled in [true, false] {
            let row = lang.t("row", "linha"), column = lang.t("column", "coluna"), test = "            if \(row) * \(column) == 4"
            let program = LabelSteps.program(labelled: labelled, lang).replacingOccurrences(of: "        if \(row) * \(column) == 4", with: "        print!(\"{\(row)}{\(column)} \");\n\(test)")
            #expect(await rustc("#![allow(unused_labels)]\n" + inMain(program)).output == LabelSteps.turns(labelled: labelled).map { "\($0.row)\($0.column) " }.joined())
        }
    }

    // MARK: Posse e empréstimo

    @Test(arguments: AppLanguage.allCases) func ownership(_ lang: AppLanguage) async {
        #expect(await rustc(OwnershipSteps.strings(lang)).output == OwnershipSteps.stringSteps(lang).last!.output! + "\n")
        #expect(await rustc(OwnershipSteps.numbers(lang)).output == OwnershipSteps.numberSteps(lang).last!.output! + "\n")
        let word = lang.t("café", "olá")
        let sizes = await rustc(inMain("let s = String::from(\"\(word)\"); let t = s.clone(); println!(\"len {}, cap {} {:02X?} {}\", s.len(), s.capacity(), s.as_bytes(), s.as_ptr() == t.as_ptr());"))
        #expect(sizes.output == lang.t("len 5, cap 5 [63, 61, 66, C3, A9] false\n", "len 4, cap 4 [6F, 6C, C3, A1] false\n"))
    }

    /// O texto seguinte recebe o bloco que acabou de voltar, e o outro recebe um novo.
    @Test(arguments: AppLanguage.allCases) func doubleFree(_ lang: AppLanguage) async {
        let name = lang.t("name", "nome"), password = lang.t("password", "senha")
        let watched = DoubleFreeSteps.program(lang)
            .replacingOccurrences(of: "fn main() {", with: "fn main() {\n    let at;")
            .replacingOccurrences(of: "let s2 = s1;", with: "let s2 = s1;\n        at = s2.as_ptr();")
            .replacingOccurrences(of: "from(\"123\");", with: "from(\"123\");\n    println!(\"{} {}\", \(name).as_ptr() == at, \(password).as_ptr() == at);")
        #expect(await rustc(watched).output == "true false\n")
        let late = DoubleFreeSteps.program(lang).replacingOccurrences(of: "let s2 = s1;", with: "let s2 = s1; println!(\"{s1}\");")
        #expect(await rustc(late).firstError == "error[E0382]: borrow of moved value: `s1`")
    }

    @Test(arguments: AppLanguage.allCases) func pushMovesTheBuffer(_ lang: AppLanguage) async {
        let grades = lang.t("grades", "notas")
        for roomy in [false, true] {
            let program = PushSteps.program(roomy: roomy, lang), lines = program.split(separator: "\n")
            #expect(await rustc(inMain(program)).firstError == PushSteps.error(lang))
            // Sem a referência, o mesmo `push` roda, e a capacidade é a do desenho.
            let made = lines.prefix(roomy ? 2 : 1).joined(separator: "\n")
            let ran = await rustc(inMain("\(made)\nlet (cap, at) = (\(grades).capacity(), \(grades).as_ptr());\n\(grades).push(10);\nprintln!(\"{cap} {} {}\", \(grades).capacity(), at == \(grades).as_ptr());"))
            #expect(ran.output.hasPrefix(roomy ? "4 4 true" : "3 6 "))
        }
    }

    @Test(arguments: AppLanguage.allCases) func borrowLifelines(_ lang: AppLanguage) async {
        for life in BorrowLife.allCases {
            let outcome = await rustc(inMain(life.program(lang)))
            #expect((outcome.process != nil) == life.compiles, "\(life)")
            if !life.compiles {
                #expect(outcome.firstError == PushSteps.error(lang))
                #expect(outcome.diagnostics.first { $0.level == .error }?.line == life.push + 2)
            }
        }
    }

    // MARK: Textos

    @Test(arguments: AppLanguage.allCases) func slices(_ lang: AppLanguage) async {
        let text = TextCut.text(lang), count = text.utf8.count
        var cuts: [TextCut] = []
        for start in 0...count { for end in start...count { cuts.append(TextCut(text: text, start: start, end: end)) } }
        let body = "let s = \"\(text)\"; for i in 0..=\(count) { for j in i..=\(count) { println!(\"{:?}\", s.get(i..j)); } }"
        #expect(await rustc(inMain(body)).output == cuts.map { ($0.piece.map { "Some(\"\($0)\")" } ?? "None") + "\n" }.joined())
        for cut in [cuts.first { $0.brokenIndex == $0.start && $0.panic != nil }!, cuts.first { $0.brokenIndex == $0.end && $0.panic != nil }!] {
            #expect(await rustc(inMain("let s = String::from(\"\(text)\"); println!(\"{}\", &s[\(cut.start)..\(cut.end)]);")).panic?.message.contains(cut.panic!) == true)
        }
    }

    /// De qualquer corte se chega a qualquer outro, mesmo com as duas pontas juntas.
    @Test(arguments: AppLanguage.allCases) func cutNeverGetsStuck(_ lang: AppLanguage) {
        let text = TextCut.text(lang), count = text.utf8.count
        for at in 0...count {
            for (start, end) in (0...count).flatMap({ start in (start...count).map { (start, $0) } }) {
                // A alça de cima é a do fim: a única que o ponteiro alcança com as duas juntas.
                var cut = TextCut(text: text, start: at, end: at)
                let first = cut.drag(.end, to: start < at ? start : end)
                _ = cut.drag(first == .start ? .end : .start, to: start < at ? end : start)
                #expect((cut.start, cut.end) == (start, end))
            }
        }
        var cut = TextCut(text: text, start: count, end: count)
        #expect(cut.drag(.end, to: count - 3) == .start)
        #expect(cut.drag(.start, to: count + 9) == .start)
        #expect((cut.start, cut.end) == (count, count))
    }

    @Test(arguments: AppLanguage.allCases) func textHomes(_ lang: AppLanguage) async {
        let name = lang.t("name", "nome")
        let body = "let \(name) = String::from(\"\(TextHome.word(lang))\");\n" + TextHome.allCases.map { "let x: \($0.type) = \($0.code(lang)); println!(\"{}\", size_of_val(&x));" }.joined(separator: "\n")
        #expect(await rustc(inMain(body)).output == TextHome.allCases.map { "\($0.size)\n" }.joined())
    }

    // MARK: Structs e enums

    @Test func structBytes() async {
        let program = "use std::mem::offset_of;\n#[allow(dead_code)] struct U { nome: String, acessos: u32, ativo: bool }"
        let body = "println!(\"{} {} {} {} {}\", offset_of!(U, nome), offset_of!(U, acessos), offset_of!(U, ativo), size_of::<String>() + 5, size_of::<U>());"
        #expect(await rustc(inMain(body, before: program)).output == "\(UserBytes.name) \(UserBytes.visits) \(UserBytes.active) \(UserBytes.fields) \(UserBytes.size)\n")
    }

    @Test func fieldOrder() async {
        let orders = [["a", "b", "c"], ["a", "c", "b"], ["b", "a", "c"], ["b", "c", "a"], ["c", "a", "b"], ["c", "b", "a"]]
        var types = "use std::mem::offset_of;", body = "", expected = ""
        for (index, order) in orders.enumerated() {
            for asC in [true, false] {
                let name = "S\(index)\(asC ? "C" : "R")", layout = FieldOrder(order: order, asC: asC).layout
                types += "\n#[allow(dead_code)] \(asC ? "#[repr(C)] " : "")struct \(name) { \(order.map { "\($0): \(FieldOrder.types[$0]!.0)" }.joined(separator: ", ")) }"
                body += "println!(\"{} {} {} {}\", offset_of!(\(name), a), offset_of!(\(name), b), offset_of!(\(name), c), size_of::<\(name)>());\n"
                expected += ["a", "b", "c"].map { field in "\(layout.fields.first { $0.name == field }!.offset) " }.joined() + "\(layout.size)\n"
            }
        }
        #expect(await rustc(inMain(body, before: types)).output == expected)
    }

    @Test(arguments: AppLanguage.allCases) func enumLayouts(_ lang: AppLanguage) async {
        let types = lang == .pt ? """
        #![allow(dead_code)]
        enum Forma { Circulo { raio: f64 }, Retangulo { largura: f64, altura: f64 }, Triangulo { base: f64, altura: f64 } }
        enum Pagamento { Dinheiro, Pix { chave: String }, Cartao { final_do_numero: u16, parcelas: u8 } }
        """ : """
        #![allow(dead_code)]
        enum Shape { Circle { radius: f64 }, Rectangle { width: f64, height: f64 }, Triangle { base: f64, height: f64 } }
        enum Payment { Cash, Transfer { email: String }, Card { last_digits: u16, installments: u8 } }
        """
        let digits = lang.t("last_digits", "final_do_numero"), parts = lang.t("installments", "parcelas")
        let read = "\nfn bytes<T>(v: &T) { let p = v as *const T as *const std::mem::MaybeUninit<u8>; print!(\"{}\", size_of::<T>()); for i in 0..size_of::<T>() { print!(\" {:02X}\", unsafe { (*p.add(i)).assume_init() }); } println!(); }"
        for kind in EnumLayouts.kinds(lang) {
            for value in kind.values {
                #expect(value.chunks.reduce(0) { $0 + $1.count } == kind.size, "\(value.code)")
                let code = value.code.replacingOccurrences(of: "4242, 3", with: "\(digits): 4242, \(parts): 3").replacingOccurrences(of: "\"ana\"", with: "String::from(\"ana\")")
                let path = kind.name.hasPrefix("Option") ? code : "\(kind.name)::\(code)"
                let line = await rustc(inMain("let v: \(kind.name) = \(path); bytes(&v);", before: types + read)).output.split(whereSeparator: \.isWhitespace).map(String.init)
                #expect(line.first == "\(kind.size)", "\(value.code): \(line)")
                guard line.count == kind.size + 1 else { continue }
                for chunk in value.chunks where !chunk.bytes.isEmpty {
                    #expect(Array(line[(chunk.at + 1)...(chunk.at + chunk.count)]) == chunk.bytes, "\(value.code) · \(chunk.name)")
                }
                // Uma capacidade impossível tem o bit de cima aceso: passa do maior tamanho que se pode pedir.
                for chunk in value.chunks where chunk.name == lang.t("impossible capacity", "capacidade impossível") { #expect(line[chunk.at + 8] == "80") }
            }
        }
    }

    @Test(arguments: AppLanguage.allCases) func matchFunnel(_ lang: AppLanguage) async {
        let payment = lang.t("Payment", "Pagamento")
        let type = lang == .pt ? "enum Pagamento { Dinheiro, Pix { chave: String }, Cartao { final_do_numero: u16, parcelas: u8 } }"
            : "enum Payment { Cash, Transfer { email: String }, Card { last_digits: u16, installments: u8 } }"
        let digits = lang.t("last_digits", "final_do_numero")
        for generalFirst in [false, true] {
            for withoutCash in [false, true] {
                var funnel = Funnel()
                (funnel.generalFirst, funnel.withoutCash) = (generalFirst, withoutCash)
                let arms = funnel.arms.enumerated().map { "        \(payment)::\(Funnel.pattern($0.element, lang)) => \($0.offset + 1)," }.joined(separator: "\n")
                let values = Funnel.Value.allCases.map { "\(payment)::" + $0.code(lang).replacingOccurrences(of: "4242", with: "\(digits): 4242").replacingOccurrences(of: "\"ana\"", with: "String::from(\"ana\")") }
                let program = "#![allow(dead_code, unused_variables)]\n\(type)\nfn arm(p: &\(payment)) -> usize {\n    match p {\n\(arms)\n    }\n}\nfn main() {\n    for p in [\(values.joined(separator: ", "))] { print!(\"{} \", arm(&p)); }\n}\n"
                let outcome = await rustc(program)
                if withoutCash {
                    #expect(outcome.firstError == Funnel.error(lang))
                } else {
                    #expect(outcome.output == Funnel.Value.allCases.map { "\(funnel.tried($0)) " }.joined())
                    #expect(outcome.warnings == (generalFirst ? ["unreachable pattern"] : []))
                }
            }
        }
    }

    // MARK: Coleções

    @Test func vecGrowth() async {
        for reserved in [0, 9] {
            let full = VecGrowth(reserved: reserved).after(16)
            let start = reserved == 0 ? "Vec::new()" : "Vec::with_capacity(\(reserved))"
            let body = "let mut v: Vec<i32> = \(start); for i in 0..16 { v.push(i); print!(\"{} \", v.capacity()); }"
            #expect(await rustc(inMain(body)).output == (1...16).map { "\(VecGrowth(reserved: reserved).after($0).capacity) " }.joined())
            #expect(full.count == 16)
        }
        let grown = VecGrowth().after(9), roomy = VecGrowth(reserved: 9).after(9)
        #expect((grown.blocks, grown.copied) == ([4, 8, 16], 12))
        #expect((roomy.blocks, roomy.copied) == ([9], 0))
    }

    /// O campo é livre: a figura precisa de uma resposta para qualquer texto.
    @Test func toyBucketsTakeAnyKey() async {
        #expect(ToyMap([""]).keys.isEmpty)
        #expect(ToyMap.shown("") == "")
        #expect(ToyMap.shown(" a b\n") == "·a·b·")
        #expect(ToyMap.shown("maçã") == "maçã")
        #expect(ToyMap.shown("🍌🍎") == "🍌🍎")
        #expect(ToyMap.shown("👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦") == "👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦…")
        #expect(ToyMap.shown("jabuticabeira") == "jabuticabei…")
        // As duas têm o mesmo começo na tela, e são duas chaves.
        let long = ["jabuticabeira", "jabuticabeiro"]
        #expect(ToyMap(long).keys == long)
        #expect(ToyMap(long).search(long[1]) == (ToyMap.bucket(long[0]) == ToyMap.bucket(long[1]) ? 2 : 1, true))
        for key in [" ", "maçã", "🍌", "👩‍👩‍👧‍👦", String(repeating: "ã", count: 500)] {
            let program = inMain("println!(\"{}\", \"\(key)\".bytes().map(u64::from).sum::<u64>());")
            #expect(await rustc(program).output == "\(ToyMap.sum(key))\n")
            #expect(ToyMap([key]).search(key) == (1, true))
        }
        var map = ToyMap()
        for index in 0..<ToyMap.limit { map.insert("k\(index)") }
        #expect(map.isFull)
        #expect(await rustc(inMain("let mut m = std::collections::HashMap::new(); for i in 0..7 { m.insert(i, ()); } print!(\"{} \", m.capacity()); m.insert(7, ()); print!(\"{}\", m.capacity());")).output == "7 14")
    }

    /// Um campo digitável novo precisa de um teste como o de cima.
    @Test func onlyTheMapHasAField() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/RustUI/Figures").standardized
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let typed = try files.filter { try String(contentsOf: $0, encoding: .utf8).contains("TextField(") }
        #expect(typed.map(\.lastPathComponent) == ["CollectionFigures.swift"])
    }

    @Test func toyBuckets() {
        let map = ToyMap(["banana", "maçã", "uva", "kiwi"])
        #expect((0..<ToyMap.size).map { map.keys(in: $0).count } == [0, 1, 0, 0, 2, 0, 1, 0])
        #expect(map.search("kiwi") == (2, true))
        #expect(map.search("manga") == (2, false))
        #expect(map.search("pera") == (0, false))
    }

    // MARK: Erros e módulos

    @Test(arguments: AppLanguage.allCases) func errorClimb(_ lang: AppLanguage) async {
        for mode in ErrorClimb.Mode.allCases {
            let climb = ErrorClimb(mode: mode, lang: lang), outcome = await rustc(climb.program), last = climb.steps.last!
            #expect(outcome.process?.status == Int32(climb.exitCode))
            if mode == .unwrap {
                #expect(outcome.panic?.message == ErrorClimb.panic)
                #expect(outcome.panic?.location?.line == climb.steps.first(where: \.fails)?.line)
            } else {
                #expect(outcome.output == last.output + "\n")
            }
        }
    }

    @Test(arguments: AppLanguage.allCases) func moduleTree(_ lang: AppLanguage) async {
        let map = ModuleMap(lang)
        // Um programa com os mesmos itens, em que cada módulo tem uma função que tenta um caminho.
        func program(calling path: String, from module: [String]) -> String {
            func contents(_ parent: [String]) -> String {
                let items = map.items.filter { $0.parent == parent && !$0.path.isEmpty }.map { item in
                    (item.isPublic ? "pub " : "") + (item.isModule ? "mod \(item.name) {\n\(contents(item.path))\n}" : "fn \(item.name)() {}")
                }
                return items.joined(separator: "\n") + (parent == module ? "\n\(parent.isEmpty ? "fn main" : "pub fn probe")() { \(path)(); }" : "")
            }
            return "#![allow(dead_code)]\n" + contents([]) + (module.isEmpty ? "" : "\nfn main() {}")
        }
        for viewer in map.viewers {
            for item in map.functions {
                switch map.sight(of: item, from: viewer) {
                case .visible(let short, let full):
                    for path in [short, full] {
                        let outcome = await rustc(program(calling: path, from: viewer))
                        #expect(outcome.process != nil, "\(path) de \(viewer): \(outcome.firstError ?? "")")
                    }
                case .blocked(let blocked):
                    let outcome = await rustc(program(calling: (["crate"] + item.path).joined(separator: "::"), from: viewer))
                    #expect(outcome.firstError == ModuleMap.error(blocked))
                }
            }
        }
    }

    // MARK: Genéricos e traits

    @Test(arguments: AppLanguage.allCases) func genericCopies(_ lang: AppLanguage) async {
        let generic = GenericCopies(lang), name = generic.name
        let function = """
        fn \(name)<T: PartialOrd>(list: &[T]) -> &T {
            let mut best = &list[0];
            for item in list { if item > best { best = item; } }
            best
        }
        fn address<T: PartialOrd>() -> usize { \(name)::<T> as fn(&[T]) -> &T as usize }
        """
        let results = generic.calls.map { "println!(\"{} {}\", \(name)::<\($0.type)>(\($0.argument)), size_of::<\($0.type)>());" }
        let addresses = "println!(\"{} {}\", address::<i32>() == address::<i32>(), address::<i32>() == address::<&str>());"
        let outcome = await rustc(inMain((results + [addresses]).joined(separator: "\n"), before: function))
        #expect(outcome.output == generic.calls.map { "\($0.result) \($0.size)\n" }.joined() + "true false\n")
        #expect(generic.copies([0, 1, 3]) == ["i32", "&str"])
    }

    @Test(arguments: AppLanguage.allCases) func questionFrom(_ lang: AppLanguage) async {
        for target in ErrorConversion.Target.allCases {
            for hasImpl in [true, false] {
                let conversion = ErrorConversion(target: target, hasImpl: hasImpl, lang: lang)
                let outcome = await rustc(conversion.program)
                if conversion.works {
                    let error = "ParseIntError { kind: InvalidDigit }"
                    #expect(outcome.output == "Err(\(conversion.result.replacingOccurrences(of: "ParseIntError", with: error)))\n")
                } else {
                    #expect(outcome.firstError == ErrorConversion.error + "`\(conversion.own)`")
                }
            }
        }
    }

    @Test(arguments: AppLanguage.allCases) func orphanRule(_ lang: AppLanguage) async {
        let summary = lang.t("Summary", "Resumo"), order = lang.t("Order", "Pedido")
        for owner in TraitOwner.allCases {
            let method = owner.ownTrait ? "{}" : "{ fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result { write!(f, \"x\") } }"
            let outcome = await rustc("#![allow(dead_code, unused_imports)]\nuse std::fmt::Display;\ntrait \(summary) {}\nstruct \(order);\n\(owner.line(lang)) \(method)\nfn main() {}\n")
            #expect(outcome.firstError == (owner.allowed ? nil : TraitOwner.error))
        }
    }

    @Test(arguments: AppLanguage.allCases) func operators(_ lang: AppLanguage) async {
        let point = lang.t("Point", "Ponto")
        let plain = "#![allow(dead_code, unused_mut, unused_variables, unused_must_use)]\nstruct \(point);"
        let rich = """
        #![allow(unused_mut, unused_variables)]
        use std::ops::{Add, AddAssign, Deref, Index};
        #[derive(Clone, Copy, PartialEq, Debug)] struct \(point)(i32);
        impl Add for \(point) { type Output = \(point); fn add(self, o: \(point)) -> \(point) { \(point)(self.0 + o.0) } }
        impl AddAssign for \(point) { fn add_assign(&mut self, o: \(point)) { self.0 += o.0; } }
        impl Index<i32> for \(point) { type Output = i32; fn index(&self, _: i32) -> &i32 { &self.0 } }
        impl Deref for \(point) { type Target = i32; fn deref(&self) -> &i32 { &self.0 } }
        """
        for operation in OperatorCall.all(lang) {
            let without = await rustc(inMain("let mut a = \(point); let b = \(point); let i = 0; \(operation.id);", before: plain))
            #expect(without.firstError == operation.error)
            let changes = operation.id.contains("+=")
            func value(_ code: String) -> String { changes ? "{ let mut a = \(point)(3); let b = \(point)(4); \(code); a }" : "{ let a = \(point)(3); let b = \(point)(4); let i = 0; \(code) }" }
            let same = await rustc(inMain("println!(\"{}\", \(value(operation.id)) == \(value(operation.call)));", before: rich))
            #expect(same.output == "true\n", "\(operation.id): \(same.firstError ?? same.output)")
        }
    }
}
