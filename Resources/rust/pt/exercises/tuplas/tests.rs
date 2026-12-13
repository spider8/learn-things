use super::*;

/// 17 dividido por 5 dá 3, resto 2
#[test]
fn divide_com_resto() {
    assert_eq!(dividir(17, 5), (3, 2));
}

/// Divisão exata tem resto zero
#[test]
fn divide_exata() {
    assert_eq!(dividir(20, 4), (5, 0));
}

/// Divisor maior que o dividendo
#[test]
fn divisor_maior() {
    assert_eq!(dividir(3, 7), (0, 3));
}

/// O meio entre a origem e (4, 2) é (2, 1)
#[test]
fn ponto_medio_simples() {
    assert_eq!(ponto_medio((0.0, 0.0), (4.0, 2.0)), (2.0, 1.0));
}

/// O ponto médio funciona com coordenadas negativas
#[test]
fn ponto_medio_negativo() {
    assert_eq!(ponto_medio((-3.0, 5.0), (1.0, -1.0)), (-1.0, 2.0));
}

/// 135 minutos são 2 horas e 15 minutos
#[test]
fn converte_minutos() {
    assert_eq!(horas_e_minutos(135), (2, 15));
}

/// Menos de uma hora
#[test]
fn menos_de_uma_hora() {
    assert_eq!(horas_e_minutos(59), (0, 59));
}
