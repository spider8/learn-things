use super::*;

/// Uma conta nova começa com saldo zero
#[test]
fn nova() {
    let conta = Conta::new("Bia");
    assert_eq!(conta.titular, "Bia");
    assert_eq!(conta.saldo, 0);
}

/// Depósitos somam no saldo
#[test]
fn depositos() {
    let mut conta = Conta::new("Bia");
    conta.depositar(500);
    conta.depositar(250);
    assert_eq!(conta.saldo, 750);
}

/// Um saque com saldo suficiente desconta e devolve true
#[test]
fn saque_ok() {
    let mut conta = Conta::new("Bia");
    conta.depositar(1_000);
    assert!(conta.sacar(400));
    assert_eq!(conta.saldo, 600);
}

/// Um saque maior que o saldo é recusado e não mexe no saldo
#[test]
fn saque_recusado() {
    let mut conta = Conta::new("Bia");
    conta.depositar(100);
    assert!(!conta.sacar(101));
    assert_eq!(conta.saldo, 100);
}

/// Dá para sacar o saldo inteiro
#[test]
fn saque_total() {
    let mut conta = Conta::new("Bia");
    conta.depositar(100);
    assert!(conta.sacar(100));
    assert_eq!(conta.saldo, 0);
}

/// O extrato mostra reais e centavos com dois dígitos
#[test]
fn extrato() {
    let mut conta = Conta::new("Ana");
    conta.depositar(10_000);
    conta.sacar(2_550);
    assert_eq!(conta.extrato(), "Ana: R$ 74,50");
    let mut outra = Conta::new("Caio");
    outra.depositar(1_005);
    assert_eq!(outra.extrato(), "Caio: R$ 10,05");
}

/// Depósitos de zero ou menos não alteram o saldo
#[test]
fn depositar_invalido() {
    let mut conta = Conta::new("Ana");
    conta.depositar(500);
    for centavos in [0, -100, i64::MIN] {
        conta.depositar(centavos);
        assert_eq!(conta.saldo, 500);
    }
}

/// Saques de zero ou menos são recusados sem alterar o saldo
#[test]
fn sacar_invalido() {
    let mut conta = Conta::new("Ana");
    conta.depositar(500);
    for centavos in [0, -100, i64::MIN] {
        assert!(!conta.sacar(centavos));
        assert_eq!(conta.saldo, 500);
    }
}

/// Um centavo só entra e sai
#[test]
fn um_centavo() {
    let mut conta = Conta::new("Ana");
    conta.depositar(1);
    assert_eq!(conta.saldo, 1);
    assert!(conta.sacar(1));
    assert_eq!(conta.saldo, 0);
}
