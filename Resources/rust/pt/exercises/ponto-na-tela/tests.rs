use super::*;

/// Um ponto aparece como (x, y)
#[test]
fn point() {
    assert_eq!(Point { x: 1, y: -2 }.to_string(), "(1, -2)");
}

/// Um segmento mostra os dois pontos
#[test]
fn segment() {
    let s = Segment { start: Point { x: 0, y: 0 }, end: Point { x: 3, y: -4 } };
    assert_eq!(format!("{s}"), "(0, 0) até (3, -4)");
}
