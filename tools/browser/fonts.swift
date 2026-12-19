// Gera Resources/browser/js/fonts.ts: as fontes de bolso. Para cada uma das cinco fontes do curso,
// nos quatro estilos, guarda em unidades da fonte o avanço de cada caractere, os pares de kerning,
// as ligaduras e as métricas verticais. Somar a tabela dá a mesma largura que o CoreText, que é o
// que o WebKit usa no Mac; --check confere isso num corpus, em vários tamanhos.
//
//   swift tools/browser/fonts.swift              grava fonts.ts
//   swift tools/browser/fonts.swift --check      confere a tabela contra o CoreText

import AppKit
import CoreText

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
let families = ["Helvetica", "Georgia", "Times", "Verdana", "Menlo"]
let styles: [(weight: String, style: String, traits: CTFontSymbolicTraits)] = [
    ("normal", "normal", []), ("bold", "normal", .traitBold), ("normal", "italic", .traitItalic), ("bold", "italic", [.traitBold, .traitItalic]),
]
// Latin-1 visível, sem o hífen condicional (U+00AD), que não tem desenho, e as pontuações de texto.
let chars: [Character] = (0x20...0x7E).map { Character(UnicodeScalar($0)!) }
    + (0xA0...0xFF).filter { $0 != 0xAD }.map { Character(UnicodeScalar($0)!) }
    + ["–", "—", "‘", "’", "“", "”", "…", "•"]

func font(_ family: String, _ traits: CTFontSymbolicTraits, _ size: CGFloat) -> CTFont {
    let base = CTFontCreateWithName(family as CFString, size, nil)
    return traits.isEmpty ? base : CTFontCreateCopyWithSymbolicTraits(base, 0, nil, traits, traits) ?? base
}

func line(_ text: String, _ font: CTFont) -> CTLine {
    CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
}

func width(_ text: String, _ font: CTFont) -> Double {
    CTLineGetTypographicBounds(line(text, font), nil, nil, nil)
}

struct Face {
    let key: String
    let upem: Double
    let ascent, descent, lineGap: Double
    var advances: [Character: Double] = [:]
    var kerning: [String: Double] = [:]
    var ligatures: [String: Double] = [:]
}

func extract() -> [Face] {
    families.flatMap { family in
        styles.map { style in
            let upem = Double(CTFontGetUnitsPerEm(font(family, style.traits, 12)))
            // No tamanho igual às unidades por em, uma unidade da fonte vale um ponto.
            let f = font(family, style.traits, CGFloat(upem))
            var face = Face(key: "\(family)|\(style.weight)|\(style.style)", upem: upem,
                            ascent: CTFontGetAscent(f), descent: CTFontGetDescent(f), lineGap: CTFontGetLeading(f))
            for c in chars { face.advances[c] = width(String(c), f) }
            for a in chars {
                for b in chars {
                    let pair = String(a) + String(b)
                    let both = width(pair, f)
                    if CTLineGetGlyphCount(line(pair, f)) < 2 {
                        face.ligatures[pair] = both
                    } else if abs(both - face.advances[a]! - face.advances[b]!) > 1e-9 {
                        face.kerning[pair] = both - face.advances[a]! - face.advances[b]!
                    }
                }
            }
            // O kerning é entre desenhos, e uma ligadura é um desenho: "f" antes de "fi" não tem o
            // mesmo kerning que "f" antes de "f". A chave é o texto dos dois desenhos juntos.
            for (lig, ligWidth) in face.ligatures {
                for c in chars {
                    let before = String(c) + lig
                    let k1 = width(before, f) - face.advances[c]! - ligWidth
                    if abs(k1) > 1e-9 { face.kerning[before] = k1 }
                    let after = lig + String(c)
                    let k2 = width(after, f) - ligWidth - face.advances[c]!
                    if abs(k2) > 1e-9 { face.kerning[after] = k2 }
                }
            }
            return face
        }
    }
}

/// A mesma conta de `measureText` em kernel.ts.
func tableWidth(_ text: String, _ face: Face, _ size: Double) -> Double {
    let cs = Array(text)
    var units = 0.0
    var previous = ""
    var i = 0
    while i < cs.count {
        var glyph = String(cs[i])
        if i + 1 < cs.count, face.ligatures[glyph + String(cs[i + 1])] != nil { glyph += String(cs[i + 1]) }
        if !previous.isEmpty { units += face.kerning[previous + glyph] ?? 0 }
        units += face.ligatures[glyph] ?? face.advances[cs[i]] ?? face.advances["?"]!
        previous = glyph
        i += glyph.count
    }
    return units * size / face.upem
}

func number(_ v: Double) -> String {
    v == v.rounded() ? String(Int(v)) : String(format: "%.4f", v)
}

func json(_ s: String) -> String {
    String(data: try! JSONSerialization.data(withJSONObject: [s]), encoding: .utf8)!.dropFirst().dropLast().description
}

func write(_ faces: [Face]) throws {
    var out = """
    /* Gerado por tools/browser/fonts.swift a partir do CoreText deste Mac: não edite à mão.
       As fontes de bolso: para cada fonte e estilo, em unidades da fonte (upem por em), o avanço de
       cada caractere, o kerning de cada par que tem, as ligaduras de dois caracteres e as métricas
       verticais. Somar avanço e kerning dá a largura que o WebKit mede. */

    type FontFace = {
      upem: number;
      ascent: number;
      descent: number;
      lineGap: number;
      advances: Record<string, number>;
      kerning: Record<string, number>;
      ligatures: Record<string, number>;
    };

    var FONT_FACES: Record<string, FontFace> = {

    """
    for face in faces {
        let adv = chars.map { "\(json(String($0))): \(number(face.advances[$0]!))" }.joined(separator: ", ")
        let kern = face.kerning.keys.sorted().map { "\(json($0)): \(number(face.kerning[$0]!))" }.joined(separator: ", ")
        let lig = face.ligatures.keys.sorted().map { "\(json($0)): \(number(face.ligatures[$0]!))" }.joined(separator: ", ")
        out += """
          \(json(face.key)): {
            upem: \(number(face.upem)), ascent: \(number(face.ascent)), descent: \(number(face.descent)), lineGap: \(number(face.lineGap)),
            advances: { \(adv) },
            kerning: { \(kern) },
            ligatures: { \(lig) },
          },

        """
    }
    out += "};\n"
    try out.write(to: root.appendingPathComponent("Resources/browser/js/fonts.ts"), atomically: true, encoding: .utf8)
    print("fonts.ts: \(faces.count) faces, \(faces.map(\.kerning.count).reduce(0, +)) kerning pairs, ligatures \(Set(faces.flatMap(\.ligatures.keys)).sorted())")
}

/// Confere a tabela contra o CoreText: cada palavra das leituras dos cursos, com e sem o espaço
/// depois, em todos os tamanhos inteiros de 9 a 48 px e em três que não são inteiros.
func check(_ faces: [Face]) throws {
    let resources = root.appendingPathComponent("Resources")
    var words = Set<String>()
    let files = FileManager.default.enumerator(at: resources, includingPropertiesForKeys: nil)!
    for case let url as URL in files where url.pathExtension == "md" {
        for w in try String(contentsOf: url, encoding: .utf8).split(whereSeparator: { $0 == " " || $0 == "\n" }) {
            let s = String(w).filter(chars.contains)
            if !s.isEmpty { words.insert(s); words.insert(s + " ") }
        }
    }
    var total = 0, bad = 0, worst = 0.0
    for face in faces {
        let parts = face.key.split(separator: "|").map(String.init)
        let traits = styles.first { $0.weight == parts[1] && $0.style == parts[2] }!.traits
        for size in Array(stride(from: 9.0, through: 48.0, by: 1)) + [10.671875, 13.28125, 21.4375] {
            let f = font(parts[0], traits, CGFloat(size))
            for w in words {
                let e = abs(width(w, f) - tableWidth(w, face, size))
                total += 1
                worst = max(worst, e)
                if e > 1e-6 {
                    bad += 1
                    if bad <= 10 { print("diverge:", face.key, size, w.debugDescription) }
                }
            }
        }
    }
    print("\(words.count) words, \(total) measurements, \(bad) diverge, largest error \(worst)")
    if bad > 0 { exit(1) }
}

let faces = extract()
if CommandLine.arguments.contains("--check") { try check(faces) } else { try write(faces) }
