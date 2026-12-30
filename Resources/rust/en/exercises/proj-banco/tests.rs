use super::*;

/// Open, deposit and withdraw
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

/// Rejects zero and negative amounts
#[test]
fn case_2() {
    let mut b = Bank::new();
    b.open("Ana");
    assert_eq!(b.deposit("Ana", 0), Err(BankError::InvalidAmount));
    assert_eq!(b.deposit("Ana", -50), Err(BankError::InvalidAmount));
    assert_eq!(b.withdraw("Ana", -50), Err(BankError::InvalidAmount));
    assert_eq!(b.balance("Ana"), Some(0));
}

/// Valid transfer updates both accounts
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

/// Transfer to missing account leaves source untouched
#[test]
fn case_4() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 500).unwrap();
    assert_eq!(b.transfer("Ana", "Ghost", 200), Err(BankError::AccountNotFound));
    assert_eq!(b.balance("Ana"), Some(500));
    assert_eq!(b.transfer("Ana", "Ana", 100), Err(BankError::SameAccount));
    assert_eq!(b.balance("Ana"), Some(500));
}

/// Insufficient funds keeps state unchanged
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

/// A credit past i64::MAX returns an error and changes nothing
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

/// Withdrawals and transfers follow the same rules, and a refusal changes nothing
#[test]
fn case_7() {
    let mut b = Bank::new();
    b.open("Ana");
    b.open("Bia");
    let before = b.history().len();
    b.deposit("Ana", 100).unwrap();
    b.deposit("Bia", 100).unwrap();
    assert_eq!(b.withdraw("Ana", 101), Err(BankError::InsufficientFunds));
    assert_eq!(b.withdraw("Ghost", 1), Err(BankError::AccountNotFound));
    assert_eq!(b.deposit("Ghost", 1), Err(BankError::AccountNotFound));
    for cents in [0, -50] {
        assert_eq!(b.transfer("Ana", "Bia", cents), Err(BankError::InvalidAmount));
    }
    assert_eq!((b.balance("Ana"), b.balance("Bia")), (Some(100), Some(100)));
    assert_eq!(b.history().len() - before, 2);
}

/// The whole balance can come out, and zero is not a withdrawal
#[test]
fn case_8() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 100).unwrap();
    assert_eq!(b.withdraw("Ana", 0), Err(BankError::InvalidAmount));
    assert_eq!(b.withdraw("Ana", 100), Ok(0));
}

/// Trying to open an account again keeps its balance
#[test]
fn case_9() {
    let mut b = Bank::new();
    b.open("Ana");
    b.deposit("Ana", 100).unwrap();
    assert!(!b.open("Ana"));
    assert_eq!(b.balance("Ana"), Some(100));
}

/// A transfer from an account that was never opened is refused
#[test]
fn case_10() {
    let mut b = Bank::new();
    b.open("Ana");
    assert_eq!(b.transfer("Ghost", "Ana", 1), Err(BankError::AccountNotFound));
    assert_eq!((b.balance("Ghost"), b.balance("Ana")), (None, Some(0)));
}
