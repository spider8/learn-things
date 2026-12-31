use super::*;

/// 17 dividido por 5 dá 3, resto 2
#[test]
fn divides_with_remainder() {
    assert_eq!(divide(17, 5), (3, 2));
}

/// Divisão exata tem resto zero
#[test]
fn divides_exactly() {
    assert_eq!(divide(20, 4), (5, 0));
}

/// Divisor maior que o dividendo
#[test]
fn larger_divisor() {
    assert_eq!(divide(3, 7), (0, 3));
}

/// O meio entre a origem e (4, 2) é (2, 1)
#[test]
fn simple_midpoint() {
    assert_eq!(midpoint((0.0, 0.0), (4.0, 2.0)), (2.0, 1.0));
}

/// O ponto médio funciona com coordenadas negativas
#[test]
fn negative_midpoint() {
    assert_eq!(midpoint((-3.0, 5.0), (1.0, -1.0)), (-1.0, 2.0));
}

/// 135 minutos são 2 horas e 15 minutos
#[test]
fn converts_minutes() {
    assert_eq!(hours_and_minutes(135), (2, 15));
}

/// Menos de uma hora
#[test]
fn less_than_an_hour() {
    assert_eq!(hours_and_minutes(59), (0, 59));
}
