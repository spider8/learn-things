use super::*;

/// Aplica tipos diferentes na ordem
#[test]
fn caso_1() {
    let regras: Vec<Box<dyn Regra>> = vec![
        Box::new(DescontoPercentual(10)),
        Box::new(DescontoFixo(500)),
    ];
    assert_eq!(aplicar_todas(10_000, &regras), 8_500);
}

/// Nunca fica negativo e aceita percentual acima de 100
#[test]
fn caso_2() {
    let regras: Vec<Box<dyn Regra>> = vec![Box::new(DescontoFixo(9999))];
    assert_eq!(aplicar_todas(100, &regras), 0);
    let r2: Vec<Box<dyn Regra>> = vec![Box::new(DescontoPercentual(150))];
    assert_eq!(aplicar_todas(100, &r2), 0);
}

/// Aceita tipo novo definido pelo chamador
#[test]
fn caso_3() {
    struct Half;
    impl Regra for Half { fn aplicar(&self, v: i64) -> i64 { v / 2 } }
    let regras: Vec<Box<dyn Regra>> = vec![Box::new(Half), Box::new(DescontoFixo(10))];
    assert_eq!(aplicar_todas(100, &regras), 40);
}

/// A divisão arredonda o que sobra a pagar, e não o desconto
#[test]
fn caso_4() {
    let regras: Vec<Box<dyn Regra>> = vec![Box::new(DescontoPercentual(10))];
    assert_eq!(aplicar_todas(99, &regras), 89);
}
