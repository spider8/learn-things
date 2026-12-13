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
    verificar_capacidade(|used, cap| used <= cap);
}

/// Detecta quem sempre aceita
#[test]
#[should_panic]
fn caso_3() {
    verificar_capacidade(|_, _| true);
}

/// Detecta quem sempre recusa
#[test]
#[should_panic]
fn caso_4() {
    verificar_capacidade(|_, _| false);
}

/// Detecta capacidade zero aceita
#[test]
#[should_panic]
fn caso_5() {
    verificar_capacidade(|used, cap| cap == 0 || used < cap);
}
