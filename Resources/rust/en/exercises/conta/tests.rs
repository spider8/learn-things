use super::*;

/// A new account starts with a zero balance
#[test]
fn new_account() {
    let account = Account::new("Bea");
    assert_eq!(account.holder, "Bea");
    assert_eq!(account.balance, 0);
}

/// Deposits add to the balance
#[test]
fn deposits() {
    let mut account = Account::new("Bea");
    account.deposit(500);
    account.deposit(250);
    assert_eq!(account.balance, 750);
}

/// A withdrawal with enough balance subtracts and returns true
#[test]
fn withdrawal_ok() {
    let mut account = Account::new("Bea");
    account.deposit(1_000);
    assert!(account.withdraw(400));
    assert_eq!(account.balance, 600);
}

/// A withdrawal larger than the balance is refused and leaves the balance alone
#[test]
fn withdrawal_refused() {
    let mut account = Account::new("Bea");
    account.deposit(100);
    assert!(!account.withdraw(101));
    assert_eq!(account.balance, 100);
}

/// You can withdraw the whole balance
#[test]
fn withdraw_everything() {
    let mut account = Account::new("Bea");
    account.deposit(100);
    assert!(account.withdraw(100));
    assert_eq!(account.balance, 0);
}

/// The statement shows dollars and cents with two digits
#[test]
fn statement() {
    let mut account = Account::new("Ana");
    account.deposit(10_000);
    account.withdraw(2_550);
    assert_eq!(account.statement(), "Ana: $74.50");
    let mut other = Account::new("Carl");
    other.deposit(1_005);
    assert_eq!(other.statement(), "Carl: $10.05");
}

/// Deposits of zero or less leave the balance alone
#[test]
fn deposit_invalid() {
    let mut account = Account::new("Ana");
    account.deposit(500);
    for cents in [0, -100, i64::MIN] {
        account.deposit(cents);
        assert_eq!(account.balance, 500);
    }
}

/// Withdrawals of zero or less fail and leave the balance alone
#[test]
fn withdraw_invalid() {
    let mut account = Account::new("Ana");
    account.deposit(500);
    for cents in [0, -100, i64::MIN] {
        assert!(!account.withdraw(cents));
        assert_eq!(account.balance, 500);
    }
}

/// A single cent goes in and comes out
#[test]
fn one_cent() {
    let mut account = Account::new("Ana");
    account.deposit(1);
    assert_eq!(account.balance, 1);
    assert!(account.withdraw(1));
    assert_eq!(account.balance, 0);
}
