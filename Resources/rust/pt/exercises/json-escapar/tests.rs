use super::*;

/// Escapa aspas, barra invertida, quebra de linha, retorno de carro e tab
#[test]
fn caso_1() {
    assert_eq!(escapar_string("a\"b\\c\nd\te\rf"), "\"a\\\"b\\\\c\\nd\\te\\rf\"");
}

/// Serializa struct completa em JSON
#[test]
fn caso_2() {
    let r = Registro { nome: "Ana \"Dev\"".into(), ativo: false, pontos: -5 };
    assert_eq!(para_json(&r), "{\"nome\":\"Ana \\\"Dev\\\"\",\"ativo\":false,\"pontos\":-5}");
}

/// Outros caracteres de controle viram \u00XX, e acentos passam como estão
#[test]
fn caso_3() {
    assert_eq!(escapar_string("\u{0}x\u{1f}"), "\"\\u0000x\\u001f\"");
    assert_eq!(escapar_string("ação"), "\"ação\"");
    assert_eq!(escapar_string("\u{8}\u{c}\u{7f}"), "\"\\u0008\\u000c\u{7f}\"");
}

/// Nenhum caractere abaixo de U+0020 sai cru
#[test]
fn caso_4() {
    for n in 0u8..0x20 {
        let saida = escapar_string(&char::from(n).to_string());
        assert!(!saida.chars().any(|c| c < ' '), "U+{n:04X} saiu cru em {saida:?}");
    }
}
