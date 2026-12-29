use super::*;

/// Aceita a implementação correta
#[test]
fn caso_1() {
    verificar_capacidade(|used, cap| used < cap);
}

/// Detecta <= no limite
#[test]
#[should_panic]
fn caso_2() {
    // Versão errada: aceita mais uma mensagem com a caixa exatamente cheia.
    verificar_capacidade(|used, cap| used <= cap);
}

/// Detecta quem sempre aceita
#[test]
#[should_panic]
fn caso_3() {
    // Versão errada: aceita sempre, mesmo com a caixa cheia.
    verificar_capacidade(|_, _| true);
}

/// Detecta quem sempre recusa
#[test]
#[should_panic]
fn caso_4() {
    // Versão errada: recusa sempre, mesmo com espaço sobrando.
    verificar_capacidade(|_, _| false);
}

/// Detecta capacidade zero aceita
#[test]
#[should_panic]
fn caso_5() {
    // Versão errada: aceita qualquer mensagem numa caixa de capacidade zero.
    verificar_capacidade(|used, cap| cap == 0 || used < cap);
}
