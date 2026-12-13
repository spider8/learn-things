use super::*;

/// Verde, amarelo, vermelho e de volta ao verde
#[test]
fn ciclo() {
    assert_eq!(Sinal::Verde.proximo(), Sinal::Amarelo);
    assert_eq!(Sinal::Amarelo.proximo(), Sinal::Vermelho);
    assert_eq!(Sinal::Vermelho.proximo(), Sinal::Verde);
}

/// Quanto tempo cada sinal dura
#[test]
fn tempos() {
    assert_eq!(Sinal::Verde.segundos(), 40);
    assert_eq!(Sinal::Amarelo.segundos(), 5);
    assert_eq!(Sinal::Vermelho.segundos(), 45);
}

/// Um ciclo completo dura 90 segundos
#[test]
fn ciclo_completo() {
    let mut sinal = Sinal::Verde;
    let mut total = 0;
    for _ in 0..3 {
        total += sinal.segundos();
        sinal = sinal.proximo();
    }
    assert_eq!(total, 90);
    assert_eq!(sinal, Sinal::Verde);
}
