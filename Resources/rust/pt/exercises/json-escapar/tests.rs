use super::*;

/// Escapa aspas, barra invertida, quebra de linha e tab
#[test]
fn caso_1() {
    assert_eq!(escapar_string("a\"b\\c\nd\te"), "\"a\\\"b\\\\c\\nd\\te\"");
}

/// Serializa struct completa em JSON
#[test]
fn caso_2() {
    let r = Registro { nome: "Ana \"Dev\"".into(), ativo: false, pontos: -5 };
    assert_eq!(para_json(&r), "{\"nome\":\"Ana \\\"Dev\\\"\",\"ativo\":false,\"pontos\":-5}");
}
