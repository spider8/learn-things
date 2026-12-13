use super::*;

/// Aumentar no meio da escala soma o passo
#[test]
fn aumenta_normal() {
    assert_eq!(aumentar(100, 20), 120);
}

/// Aumentar perto do máximo para em 255
#[test]
fn aumenta_ate_o_maximo() {
    assert_eq!(aumentar(250, 10), 255);
}

/// Diminuir no meio da escala subtrai o passo
#[test]
fn diminui_normal() {
    assert_eq!(diminuir(100, 20), 80);
}

/// Diminuir perto do zero para em 0
#[test]
fn diminui_ate_zero() {
    assert_eq!(diminuir(5, 10), 0);
}

/// A cor seguinte à 7 é a 8
#[test]
fn proxima_cor_normal() {
    assert_eq!(proxima_cor(7), 8);
}

/// Depois da cor 255 vem a 0
#[test]
fn cor_da_a_volta() {
    assert_eq!(proxima_cor(255), 0);
}
