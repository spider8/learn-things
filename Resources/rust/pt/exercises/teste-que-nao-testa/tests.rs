use super::*;

/// Aceita a implementação correta
#[test]
fn case_1() {
    check_discount(|price| if price >= 100 { price - price / 10 } else { price });
}

/// Detecta quem esquece o desconto
#[test]
#[should_panic]
fn case_2() {
    // Versão errada: cobra sempre o preço cheio.
    check_discount(|price| price);
}

/// Detecta desconto em toda compra
#[test]
#[should_panic]
fn case_3() {
    // Versão errada: dá o desconto em toda compra, até nas pequenas.
    check_discount(|price| price - price / 10);
}

/// Detecta quem começa depois de 100
#[test]
#[should_panic]
fn case_4() {
    // Versão errada: só dá o desconto acima de 100, e não a partir de 100.
    check_discount(|price| if price > 100 { price - price / 10 } else { price });
}

/// Detecta quem começa cedo demais
#[test]
#[should_panic]
fn case_5() {
    // Versão errada: dá o desconto a partir de 50.
    check_discount(|price| if price >= 50 { price - price / 10 } else { price });
}

/// Detecta desconto de 20%
#[test]
#[should_panic]
fn case_6() {
    // Versão errada: dá 20% de desconto, e não 10%.
    check_discount(|price| if price >= 100 { price - price / 5 } else { price });
}
