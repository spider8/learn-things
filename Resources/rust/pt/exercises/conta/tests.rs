use super::*;

/// Uma conta nova começa com saldo zero
#[test]
fn new_account() {
    let account = Account::new("Bia");
    assert_eq!(account.holder, "Bia");
    assert_eq!(account.balance, 0);
}

/// Depósitos somam no saldo
#[test]
fn deposits() {
    let mut account = Account::new("Bia");
    account.deposit(500);
    account.deposit(250);
    assert_eq!(account.balance, 750);
}

/// Um saque com saldo suficiente desconta e devolve true
#[test]
fn withdrawal_ok() {
    let mut account = Account::new("Bia");
    account.deposit(1_000);
    assert!(account.withdraw(400));
    assert_eq!(account.balance, 600);
}

/// Um saque maior que o saldo é recusado e não mexe no saldo
#[test]
fn withdrawal_refused() {
    let mut account = Account::new("Bia");
    account.deposit(100);
    assert!(!account.withdraw(101));
    assert_eq!(account.balance, 100);
}

/// Dá para sacar o saldo inteiro
#[test]
fn withdraw_everything() {
    let mut account = Account::new("Bia");
    account.deposit(100);
    assert!(account.withdraw(100));
    assert_eq!(account.balance, 0);
}

/// O extrato mostra reais e centavos com dois dígitos
#[test]
fn statement() {
    let mut account = Account::new("Ana");
    account.deposit(10_000);
    account.withdraw(2_550);
    assert_eq!(account.statement(), "Ana: R$ 74,50");
    let mut other = Account::new("Caio");
    other.deposit(1_005);
    assert_eq!(other.statement(), "Caio: R$ 10,05");
}

/// Depósitos de zero ou menos não alteram o saldo
#[test]
fn deposit_invalid() {
    let mut account = Account::new("Ana");
    account.deposit(500);
    for cents in [0, -100, i64::MIN] {
        account.deposit(cents);
        assert_eq!(account.balance, 500);
    }
}

/// Saques de zero ou menos são recusados sem alterar o saldo
#[test]
fn withdraw_invalid() {
    let mut account = Account::new("Ana");
    account.deposit(500);
    for cents in [0, -100, i64::MIN] {
        assert!(!account.withdraw(cents));
        assert_eq!(account.balance, 500);
    }
}

/// Um centavo só entra e sai
#[test]
fn one_cent() {
    let mut account = Account::new("Ana");
    account.deposit(1);
    assert_eq!(account.balance, 1);
    assert!(account.withdraw(1));
    assert_eq!(account.balance, 0);
}
