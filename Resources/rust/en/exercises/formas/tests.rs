use super::*;

fn close(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// The area of a circle is π r²
#[test]
fn circle() {
    assert!(close(Shape::Circle { radius: 2.0 }.area(), 4.0 * PI));
}

/// The area of a rectangle is width × height
#[test]
fn rectangle() {
    assert!(close(Shape::Rectangle { width: 3.0, height: 2.5 }.area(), 7.5));
}

/// The area of a triangle is base × height / 2
#[test]
fn triangle() {
    assert!(close(Shape::Triangle { base: 4.0, height: 5.0 }.area(), 10.0));
}

/// Each shape says its own name
#[test]
fn names() {
    assert_eq!(Shape::Circle { radius: 1.0 }.name(), "circle");
    assert_eq!(Shape::Rectangle { width: 1.0, height: 1.0 }.name(), "rectangle");
    assert_eq!(Shape::Triangle { base: 1.0, height: 1.0 }.name(), "triangle");
}
