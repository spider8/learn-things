use super::*;

/// Precedência de operadores
#[test]
fn caso_1() {
    assert_eq!(avaliar("2 + 3 * 4"), Ok(14.0));
    assert_eq!(avaliar("20 - 12 / 4"), Ok(17.0));
}

/// Parênteses aninhados e decimais
#[test]
fn caso_2() {
    assert_eq!(avaliar("((2 + 3) * 4.5) - 2.5"), Ok(20.0));
}

/// Menos unário
#[test]
fn caso_3() {
    assert_eq!(avaliar("-5 + 8"), Ok(3.0));
    assert_eq!(avaliar("-(2 + 3) * 2"), Ok(-10.0));
    assert_eq!(avaliar("2 * -3"), Ok(-6.0));
    assert_eq!(avaliar("2 - -3"), Ok(5.0));
}

/// Divisão por zero
#[test]
fn caso_4() {
    assert_eq!(avaliar("10 / (5 - 5)"), Err(ErroCalc::DivisaoPorZero));
    assert_eq!(avaliar("0 / 0"), Err(ErroCalc::DivisaoPorZero));
}

/// Erros de sintaxe
#[test]
fn caso_5() {
    for bad in ["", "  ", "(2 + 3", "2 + * 3", "2 3", "2 + x"] {
        assert_eq!(avaliar(bad), Err(ErroCalc::SintaxeInvalida), "bad = {bad}");
    }
}

/// Operadores da mesma precedência agrupam da esquerda para a direita
#[test]
fn caso_6() {
    assert_eq!(avaliar("10 - 3 - 2"), Ok(5.0));
    assert_eq!(avaliar("24 / 4 / 2"), Ok(3.0));
}

/// Sobras e números malformados também são erro de sintaxe
#[test]
fn caso_7() {
    for ruim in ["2 + 3)", ")", "1.2.3", "5 é 2"] {
        assert_eq!(avaliar(ruim), Err(ErroCalc::SintaxeInvalida), "ruim = {ruim}");
    }
}

/// Os espaços são opcionais, e qualquer algarismo começa um número
#[test]
fn caso_8() {
    assert_eq!(avaliar("2+3*4"), Ok(14.0));
    assert_eq!(avaliar("(9-1)/4"), Ok(2.0));
    assert_eq!(avaliar("0.5*8"), Ok(4.0));
}
