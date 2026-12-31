use super::*;

/// Abrir, depositar e sacar
#[test]
fn case_1() {
    let mut b = Bank::new();
    assert!(b.open("Ana"));
    let before = b.history().len();
    assert!(!b.open("Ana"));
    assert!(!b.open("   "));
    assert_eq!(b.deposit("Ana", 1000), Ok(1000));
    assert_eq!(b.withdraw("Ana", 400), Ok(600));
    assert_eq!(b.balance("Ana"), Some(600));
    assert_eq!(b.history().len() - before, 2);
}

/// Recusa valores zero ou negativos
#[test]
fn case_2() {
    let mut b = Bank::new();
    b.open("Ana");
    assert_eq!(b.deposit("Ana", 0), Err(BankError::InvalidAmount));
    assert_eq!(b.deposit("Ana", -50), Err(BankError::InvalidAmount));
    assert_eq!(b.withdraw("Ana", -50), Err(BankError::InvalidAmount));
    assert_eq!(b.balance("Ana"), Some(0));
}

/// Transferência válida atualiza as duas contas
#[test]
fn case_3() {
    let mut b = Bank::new();
    b.open("Ana");
    b.open("Bia");
    let before = b.history().len();
    b.deposit("Ana", 1000).unwrap();
    assert_eq!(b.transfer("Ana", "Bia", 350), Ok(()));
    assert_eq!(b.balance("Ana"), Some(650));
    assert_eq!(b.balance("Bia"), Some(350));
    assert_eq!(b.history().len() - before, 2);
}

/// Transferência para conta inexistente não debita a origem
#[test]
fn case_4() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 500).unwrap();
    assert_eq!(b.transfer("Ana", "Fantasma", 200), Err(BankError::AccountNotFound));
    assert_eq!(b.balance("Ana"), Some(500));
    assert_eq!(b.transfer("Ana", "Ana", 100), Err(BankError::SameAccount));
    assert_eq!(b.balance("Ana"), Some(500));
}

/// Saldo insuficiente mantém tudo intacto
#[test]
fn case_5() {
    let mut b = Bank::new();
    b.open("Ana");
    b.open("Bia");
    let before = b.history().len();
    b.deposit("Ana", 100).unwrap();
    assert_eq!(b.transfer("Ana", "Bia", 150), Err(BankError::InsufficientFunds));
    assert_eq!(b.balance("Ana"), Some(100));
    assert_eq!(b.balance("Bia"), Some(0));
    assert_eq!(b.history().len() - before, 1);
}

/// Crédito que passaria de i64::MAX devolve erro e não muda nada
#[test]
fn case_6() {
    let mut b = Bank::new();
    b.open("Ana");
    b.open("Bia");
    let before = b.history().len();
    b.deposit("Ana", 1).unwrap();
    b.deposit("Bia", i64::MAX).unwrap();
    assert_eq!(b.transfer("Ana", "Bia", 1), Err(BankError::Overflow));
    assert_eq!(b.deposit("Bia", 1), Err(BankError::Overflow));
    assert_eq!(b.balance("Ana"), Some(1));
    assert_eq!(b.balance("Bia"), Some(i64::MAX));
    assert_eq!(b.history().len() - before, 2);
}

/// Saque e transferência seguem as mesmas regras, e uma recusa não muda nada
#[test]
fn case_7() {
    let mut b = Bank::new();
    b.open("Ana");
    b.open("Bia");
    let before = b.history().len();
    b.deposit("Ana", 100).unwrap();
    b.deposit("Bia", 100).unwrap();
    assert_eq!(b.withdraw("Ana", 101), Err(BankError::InsufficientFunds));
    assert_eq!(b.withdraw("Fantasma", 1), Err(BankError::AccountNotFound));
    assert_eq!(b.deposit("Fantasma", 1), Err(BankError::AccountNotFound));
    for cents in [0, -50] {
        assert_eq!(b.transfer("Ana", "Bia", cents), Err(BankError::InvalidAmount));
    }
    assert_eq!((b.balance("Ana"), b.balance("Bia")), (Some(100), Some(100)));
    assert_eq!(b.history().len() - before, 2);
}

/// Dá para sacar o saldo inteiro, e zero não é saque
#[test]
fn case_8() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 100).unwrap();
    assert_eq!(b.withdraw("Ana", 0), Err(BankError::InvalidAmount));
    assert_eq!(b.withdraw("Ana", 100), Ok(0));
}

/// Tentar abrir de novo uma conta não mexe no saldo dela
#[test]
fn case_9() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 100).unwrap();
    assert!(!b.open("Ana"));
    assert_eq!(b.balance("Ana"), Some(100));
}

/// Uma transferência de uma conta que não foi aberta é recusada
#[test]
fn case_10() {
    let mut b = Bank::new();
    b.open("Ana");
    assert_eq!(b.transfer("Fantasma", "Ana", 1), Err(BankError::AccountNotFound));
    assert_eq!((b.balance("Fantasma"), b.balance("Ana")), (None, Some(0)));
}
