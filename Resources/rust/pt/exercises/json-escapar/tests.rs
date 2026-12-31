use super::*;

/// Escapa aspas, barra invertida, quebra de linha, retorno de carro e tab
#[test]
fn case_1() {
    assert_eq!(escape_string("a\"b\\c\nd\te\rf"), "\"a\\\"b\\\\c\\nd\\te\\rf\"");
}

/// Serializa struct completa em JSON
#[test]
fn case_2() {
    let r = Record { name: "Ana \"Dev\"".into(), active: false, score: -5 };
    assert_eq!(to_json(&r), "{\"name\":\"Ana \\\"Dev\\\"\",\"active\":false,\"score\":-5}");
}

/// Outros caracteres de controle viram \u00XX, e acentos passam como estão
#[test]
fn case_3() {
    assert_eq!(escape_string("\u{0}x\u{1f}"), "\"\\u0000x\\u001f\"");
    assert_eq!(escape_string("ação"), "\"ação\"");
    assert_eq!(escape_string("\u{8}\u{c}\u{7f}"), "\"\\u0008\\u000c\u{7f}\"");
}

/// Nenhum caractere abaixo de U+0020 sai cru
#[test]
fn case_4() {
    for n in 0u8..0x20 {
        let out = escape_string(&char::from(n).to_string());
        assert!(!out.chars().any(|c| c < ' '), "U+{n:04X} saiu cru em {out:?}");
    }
}
