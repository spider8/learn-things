use super::*;

fn perto(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// A área do círculo é π r²
#[test]
fn circulo() {
    assert!(perto(Forma::Circulo { raio: 2.0 }.area(), 4.0 * PI));
}

/// A área do retângulo é largura × altura
#[test]
fn retangulo() {
    assert!(perto(Forma::Retangulo { largura: 3.0, altura: 2.5 }.area(), 7.5));
}

/// A área do triângulo é base × altura / 2
#[test]
fn triangulo() {
    assert!(perto(Forma::Triangulo { base: 4.0, altura: 5.0 }.area(), 10.0));
}

/// Cada forma diz o próprio nome
#[test]
fn nomes() {
    assert_eq!(Forma::Circulo { raio: 1.0 }.nome(), "círculo");
    assert_eq!(Forma::Retangulo { largura: 1.0, altura: 1.0 }.nome(), "retângulo");
    assert_eq!(Forma::Triangulo { base: 1.0, altura: 1.0 }.nome(), "triângulo");
}
