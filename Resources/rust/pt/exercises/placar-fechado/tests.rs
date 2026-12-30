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

/// Os campos continuam fechados para quem está fora do módulo
#[test]
fn campos_privados() {
    fn fechado(campo: &dyn std::any::Any) -> bool {
        campo.is::<()>()
    }
    let p = jogo::Placar::novo();
    assert!(fechado(&p.casa), "o campo `casa` está público");
    assert!(fechado(&p.visitante), "o campo `visitante` está público");
}

// Fora do módulo, o Rust pula um campo privado e procura o mesmo nome no alvo do Deref.
// Se o campo do placar for público, é ele que aparece aqui.
pub struct Alvo {
    casa: (),
    visitante: (),
}
impl std::ops::Deref for jogo::Placar {
    type Target = Alvo;
    fn deref(&self) -> &Self::Target {
        &Alvo { casa: (), visitante: () }
    }
}

/// O segundo gol do visitante soma com o primeiro
#[test]
fn dois_gols_do_visitante() {
    let mut p = jogo::Placar::novo();
    p.gol_do_visitante();
    p.gol_do_visitante();
    assert_eq!(p.texto(), "0 x 2");
}
