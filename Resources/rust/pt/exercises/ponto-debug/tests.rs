use super::*;

/// O ponto do meio de dois pontos
#[test]
fn ponto_do_meio() {
    let m = meio(&Ponto { x: 0, y: 0 }, &Ponto { x: 10, y: 4 });
    assert_eq!(m, Ponto { x: 5, y: 2 });
}

/// O formato de depuração mostra os campos
#[test]
fn depuracao() {
    assert_eq!(format!("{:?}", Ponto { x: 1, y: -2 }), "Ponto { x: 1, y: -2 }");
}
