use super::*;

/// Aceita a implementação correta
#[test]
fn caso_1() {
    verificar_retirada(|v| v.pop());
}

/// Detecta leitura sem remover
#[test]
#[should_panic]
fn caso_2() {
    verificar_retirada(|v| v.last().copied());
}

/// Detecta limpeza do vetor inteiro
#[test]
#[should_panic]
fn caso_3() {
    verificar_retirada(|v| { let x = v.pop(); v.clear(); x });
}

/// Detecta remoção do primeiro item
#[test]
#[should_panic]
fn caso_4() {
    verificar_retirada(|v| if v.is_empty() { None } else { Some(v.remove(0)) });
}

/// Detecta retorno falso no vetor vazio
#[test]
#[should_panic]
fn caso_5() {
    verificar_retirada(|v| v.pop().or(Some(0)));
}

/// Detecta o retorno do item errado
#[test]
#[should_panic]
fn caso_6() {
    verificar_retirada(|v| { let x = v.first().copied(); v.pop(); x });
}
