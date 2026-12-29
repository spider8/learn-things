use super::*;

/// Soma os centavos dos dois lados
#[test]
fn soma() {
    assert_eq!(Dinheiro { centavos: 650 } + Dinheiro { centavos: 420 }, Dinheiro { centavos: 1070 });
}

/// Multiplica pela quantidade
#[test]
fn multiplica() {
    assert_eq!(Dinheiro { centavos: 650 } * 3, Dinheiro { centavos: 1950 });
    assert_eq!(Dinheiro { centavos: 650 } * 0, Dinheiro { centavos: 0 });
}

/// Um estorno é um valor negativo
#[test]
fn estorno() {
    let conta = Dinheiro { centavos: 500 } + Dinheiro { centavos: 200 } * -1;
    assert_eq!(conta, Dinheiro { centavos: 300 });
}
