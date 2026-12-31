use super::*;

/// Os dois tempos ficam registrados, em ordem
#[test]
fn both_halves() {
    assert_eq!(game(), "0 x 0 | 1 x 0 | 1 x 1");
}

/// Registrar acrescenta um evento
#[test]
fn records_event() {
    let mut score = String::from("início");
    record(&mut score, "gol");
    assert_eq!(score, "início | gol");
}
