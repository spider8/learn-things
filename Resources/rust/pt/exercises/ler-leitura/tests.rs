use super::*;

/// Linha válida com espaços e sinal
#[test]
fn caso_1() {
    assert_eq!(ler_leitura(" Sol , -12 "), Ok(("Sol", -12)));
}

/// Sem vírgula
#[test]
fn caso_2() {
    assert_eq!(ler_leitura("Sol"), Err(ErroLinha::SemVirgula));
    assert_eq!(ler_leitura("  "), Err(ErroLinha::SemVirgula));
}

/// Nome vazio tem prioridade sobre número inválido
#[test]
fn caso_3() {
    assert_eq!(ler_leitura("  , abc"), Err(ErroLinha::NomeVazio));
}

/// Vírgula extra ou número fora de i32
#[test]
fn caso_4() {
    for s in ["Lua,1,2", "Lua,3000000000", "Lua,"] {
        assert_eq!(ler_leitura(s), Err(ErroLinha::NumeroInvalido));
    }
}
