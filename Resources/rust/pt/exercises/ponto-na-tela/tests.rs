use super::*;

/// Um ponto aparece como (x, y)
#[test]
fn ponto() {
    assert_eq!(Ponto { x: 1, y: -2 }.to_string(), "(1, -2)");
}

/// Um segmento mostra os dois pontos
#[test]
fn segmento() {
    let s = Segmento { inicio: Ponto { x: 0, y: 0 }, fim: Ponto { x: 3, y: -4 } };
    assert_eq!(format!("{s}"), "(0, 0) até (3, -4)");
}
