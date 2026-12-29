use super::*;

/// Aceita a implementação correta
#[test]
fn caso_1() {
    verificar_faixa(|x, lo, hi| x.clamp(lo, hi));
}

/// Detecta limite inferior ignorado
#[test]
#[should_panic]
fn caso_2() {
    // Versão errada: não sobe até min um x abaixo da faixa.
    verificar_faixa(|x, _lo, hi| x.min(hi));
}

/// Detecta limite superior ignorado
#[test]
#[should_panic]
fn caso_3() {
    // Versão errada: não desce até max um x acima da faixa.
    verificar_faixa(|x, lo, _hi| x.max(lo));
}

/// Detecta erro em faixa negativa
#[test]
#[should_panic]
fn caso_4() {
    // Versão errada: troca por 0 os limites negativos.
    verificar_faixa(|x, lo, hi| x.clamp(lo.max(0), hi.max(0)));
}

/// Detecta erro quando min == max
#[test]
#[should_panic]
fn caso_5() {
    // Versão errada: devolve o limite mais 1 quando min == max.
    verificar_faixa(|x, lo, hi| if lo == hi { lo.wrapping_add(1) } else { x.clamp(lo, hi) });
}
