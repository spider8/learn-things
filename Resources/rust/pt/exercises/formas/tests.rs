use super::*;

fn close(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// A área do círculo é π r²
#[test]
fn circle() {
    assert!(close(Shape::Circle { radius: 2.0 }.area(), 4.0 * PI));
}

/// A área do retângulo é largura × altura
#[test]
fn rectangle() {
    assert!(close(Shape::Rectangle { width: 3.0, height: 2.5 }.area(), 7.5));
}

/// A área do triângulo é base × altura / 2
#[test]
fn triangle() {
    assert!(close(Shape::Triangle { base: 4.0, height: 5.0 }.area(), 10.0));
}

/// Cada forma diz o próprio nome
#[test]
fn names() {
    assert_eq!(Shape::Circle { radius: 1.0 }.name(), "círculo");
    assert_eq!(Shape::Rectangle { width: 1.0, height: 1.0 }.name(), "retângulo");
    assert_eq!(Shape::Triangle { base: 1.0, height: 1.0 }.name(), "triângulo");
}
