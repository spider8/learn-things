use super::*;

/// O ponto do meio de dois pontos
#[test]
fn halfway_point() {
    let m = midpoint(&Point { x: 0, y: 0 }, &Point { x: 10, y: 4 });
    assert_eq!(m, Point { x: 5, y: 2 });
}

/// O formato de depuração mostra os campos
#[test]
fn debug_format() {
    assert_eq!(format!("{:?}", Point { x: 1, y: -2 }), "Point { x: 1, y: -2 }");
}
