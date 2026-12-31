use super::*;

/// Aceita a implementação correta
#[test]
fn case_1() {
    check_capacity(|used, cap| used < cap);
}

/// Detecta <= no limite
#[test]
#[should_panic]
fn case_2() {
    // Versão errada: aceita mais uma mensagem com a caixa exatamente cheia.
    check_capacity(|used, cap| used <= cap);
}

/// Detecta quem sempre aceita
#[test]
#[should_panic]
fn case_3() {
    // Versão errada: aceita sempre, mesmo com a caixa cheia.
    check_capacity(|_, _| true);
}

/// Detecta quem sempre recusa
#[test]
#[should_panic]
fn case_4() {
    // Versão errada: recusa sempre, mesmo com espaço sobrando.
    check_capacity(|_, _| false);
}

/// Detecta capacidade zero aceita
#[test]
#[should_panic]
fn case_5() {
    // Versão errada: aceita qualquer mensagem numa caixa de capacidade zero.
    check_capacity(|used, cap| cap == 0 || used < cap);
}
