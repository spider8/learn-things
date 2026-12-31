use super::*;

/// Um placar novo começa em 0 x 0
#[test]
fn starts_at_zero() {
    assert_eq!(game::Scoreboard::new().text(), "0 x 0");
}

/// Cada gol conta para o seu lado
#[test]
fn goals() {
    let mut s = game::Scoreboard::new();
    s.home_goal();
    s.home_goal();
    s.away_goal();
    assert_eq!(s.text(), "2 x 1");
}

/// Os campos continuam fechados para quem está fora do módulo
#[test]
fn private_fields() {
    fn closed(field: &dyn std::any::Any) -> bool {
        field.is::<()>()
    }
    let p = game::Scoreboard::new();
    assert!(closed(&p.home), "o campo `home` está público");
    assert!(closed(&p.away), "o campo `away` está público");
}

// Fora do módulo, o Rust pula um campo privado e procura o mesmo nome no alvo do Deref.
// Se o campo do placar for público, é ele que aparece aqui.
pub struct Decoy {
    home: (),
    away: (),
}
impl std::ops::Deref for game::Scoreboard {
    type Target = Decoy;
    fn deref(&self) -> &Self::Target {
        &Decoy { home: (), away: () }
    }
}

/// O segundo gol do visitante soma com o primeiro
#[test]
fn two_away_goals() {
    let mut s = game::Scoreboard::new();
    s.away_goal();
    s.away_goal();
    assert_eq!(s.text(), "0 x 2");
}
