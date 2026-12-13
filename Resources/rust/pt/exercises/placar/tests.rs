use super::*;

/// Os dois tempos ficam registrados, em ordem
#[test]
fn dois_tempos() {
    assert_eq!(jogo(), "0 x 0 | 1 x 0 | 1 x 1");
}

/// Registrar acrescenta um evento
#[test]
fn registra() {
    let mut placar = String::from("início");
    registrar(&mut placar, "gol");
    assert_eq!(placar, "início | gol");
}
