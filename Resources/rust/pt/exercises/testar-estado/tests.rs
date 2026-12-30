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
    // Versão errada: devolve o último item e o deixa no vetor.
    verificar_retirada(|v| v.last().copied());
}

/// Detecta limpeza do vetor inteiro
#[test]
#[should_panic]
fn caso_3() {
    // Versão errada: devolve o último item e esvazia o vetor inteiro.
    verificar_retirada(|v| { let x = v.pop(); v.clear(); x });
}

/// Detecta remoção do primeiro item
#[test]
#[should_panic]
fn caso_4() {
    // Versão errada: remove e devolve o primeiro item, e não o último.
    verificar_retirada(|v| if v.is_empty() { None } else { Some(v.remove(0)) });
}

/// Detecta retorno falso no vetor vazio
#[test]
#[should_panic]
fn caso_5() {
    // Versão errada: devolve Some(0) quando o vetor está vazio, e não None.
    verificar_retirada(|v| v.pop().or(Some(0)));
}

/// Detecta o retorno do item errado
#[test]
#[should_panic]
fn caso_6() {
    // Versão errada: remove o último item e devolve o primeiro.
    verificar_retirada(|v| { let x = v.first().copied(); v.pop(); x });
}

/// Detecta o vetor vazio que ganha um item
#[test]
#[should_panic]
fn caso_7() {
    // Versão errada: devolve None no vetor vazio, mas deixa um 0 nele.
    verificar_retirada(|v| { let x = v.pop(); if x.is_none() { v.push(0); } x });
}
