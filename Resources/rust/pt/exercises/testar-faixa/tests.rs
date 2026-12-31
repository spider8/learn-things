use super::*;

/// Aceita a implementação correta
#[test]
fn case_1() {
    check_clamp(|x, lo, hi| x.clamp(lo, hi));
}

/// Detecta limite inferior ignorado
#[test]
#[should_panic]
fn case_2() {
    // Versão errada: não sobe até min um x abaixo da faixa.
    check_clamp(|x, _lo, hi| x.min(hi));
}

/// Detecta limite superior ignorado
#[test]
#[should_panic]
fn case_3() {
    // Versão errada: não desce até max um x acima da faixa.
    check_clamp(|x, lo, _hi| x.max(lo));
}

/// Detecta erro em faixa negativa
#[test]
#[should_panic]
fn case_4() {
    // Versão errada: troca por 0 os limites negativos.
    check_clamp(|x, lo, hi| x.clamp(lo.max(0), hi.max(0)));
}

/// Detecta erro quando min == max
#[test]
#[should_panic]
fn case_5() {
    // Versão errada: devolve o limite mais 1 quando min == max.
    check_clamp(|x, lo, hi| if lo == hi { lo.wrapping_add(1) } else { x.clamp(lo, hi) });
}
