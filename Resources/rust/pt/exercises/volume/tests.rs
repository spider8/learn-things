use super::*;

/// Aumentar no meio da escala soma o passo
#[test]
fn turns_up_normally() {
    assert_eq!(turn_up(100, 20), 120);
}

/// Aumentar perto do máximo para em 255
#[test]
fn turns_up_to_the_maximum() {
    assert_eq!(turn_up(250, 10), 255);
}

/// Diminuir no meio da escala subtrai o passo
#[test]
fn turns_down_normally() {
    assert_eq!(turn_down(100, 20), 80);
}

/// Diminuir perto do zero para em 0
#[test]
fn turns_down_to_zero() {
    assert_eq!(turn_down(5, 10), 0);
}

/// A cor seguinte à 7 é a 8
#[test]
fn next_color_normal() {
    assert_eq!(next_color(7), 8);
}

/// Depois da cor 255 vem a 0
#[test]
fn color_wraps_around() {
    assert_eq!(next_color(255), 0);
}
