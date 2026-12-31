use super::*;

/// Precedência de operadores
#[test]
fn case_1() {
    assert_eq!(evaluate("2 + 3 * 4"), Ok(14.0));
    assert_eq!(evaluate("20 - 12 / 4"), Ok(17.0));
}

/// Parênteses aninhados e decimais
#[test]
fn case_2() {
    assert_eq!(evaluate("((2 + 3) * 4.5) - 2.5"), Ok(20.0));
}

/// Menos unário
#[test]
fn case_3() {
    assert_eq!(evaluate("-5 + 8"), Ok(3.0));
    assert_eq!(evaluate("-(2 + 3) * 2"), Ok(-10.0));
    assert_eq!(evaluate("2 * -3"), Ok(-6.0));
    assert_eq!(evaluate("2 - -3"), Ok(5.0));
}

/// Divisão por zero
#[test]
fn case_4() {
    assert_eq!(evaluate("10 / (5 - 5)"), Err(CalcError::DivisionByZero));
    assert_eq!(evaluate("0 / 0"), Err(CalcError::DivisionByZero));
}

/// Erros de sintaxe
#[test]
fn case_5() {
    for bad in ["", "  ", "(2 + 3", "2 + * 3", "2 3", "2 + x"] {
        assert_eq!(evaluate(bad), Err(CalcError::InvalidSyntax), "bad = {bad}");
    }
}

/// Operadores da mesma precedência agrupam da esquerda para a direita
#[test]
fn case_6() {
    assert_eq!(evaluate("10 - 3 - 2"), Ok(5.0));
    assert_eq!(evaluate("24 / 4 / 2"), Ok(3.0));
}

/// Sobras e números malformados também são erro de sintaxe
#[test]
fn case_7() {
    for bad in ["2 + 3)", ")", "1.2.3", "5 é 2"] {
        assert_eq!(evaluate(bad), Err(CalcError::InvalidSyntax), "ruim = {bad}");
    }
}

/// Os espaços são opcionais, e qualquer algarismo começa um número
#[test]
fn case_8() {
    assert_eq!(evaluate("2+3*4"), Ok(14.0));
    assert_eq!(evaluate("(9-1)/4"), Ok(2.0));
    assert_eq!(evaluate("0.5*8"), Ok(4.0));
}
