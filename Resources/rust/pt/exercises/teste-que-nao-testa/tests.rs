use super::*;

/// Aceita a implementação correta
#[test]
fn caso_1() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
}

/// Detecta quem esquece o desconto
#[test]
#[should_panic]
fn caso_2() {
    // Versão errada: cobra sempre o preço cheio.
    verificar_desconto(|preco| preco);
}

/// Detecta desconto em toda compra
#[test]
#[should_panic]
fn caso_3() {
    // Versão errada: dá o desconto em toda compra, até nas pequenas.
    verificar_desconto(|preco| preco - preco / 10);
}

/// Detecta quem começa depois de 100
#[test]
#[should_panic]
fn caso_4() {
    // Versão errada: só dá o desconto acima de 100, e não a partir de 100.
    verificar_desconto(|preco| if preco > 100 { preco - preco / 10 } else { preco });
}

/// Detecta quem começa cedo demais
#[test]
#[should_panic]
fn caso_5() {
    // Versão errada: dá o desconto a partir de 50.
    verificar_desconto(|preco| if preco >= 50 { preco - preco / 10 } else { preco });
}

/// Detecta desconto de 20%
#[test]
#[should_panic]
fn caso_6() {
    // Versão errada: dá 20% de desconto, e não 10%.
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 5 } else { preco });
}
