use super::*;

/// Um placar novo começa em 0 x 0
#[test]
fn comeca_zerado() {
    assert_eq!(jogo::Placar::novo().texto(), "0 x 0");
}

/// Cada gol conta para o seu lado
#[test]
fn gols() {
    let mut p = jogo::Placar::novo();
    p.gol_da_casa();
    p.gol_da_casa();
    p.gol_do_visitante();
    assert_eq!(p.texto(), "2 x 1");
}
