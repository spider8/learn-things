use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
enum BankError {
    InvalidAmount,
    AccountNotFound,
    InsufficientFunds,
    SameAccount,
    Overflow,
}

struct Bank {
    accounts: HashMap<String, i64>,
    log: Vec<String>,
}

impl Bank {
    fn new() -> Self {
        Self { accounts: HashMap::new(), log: Vec::new() }
    }

    fn open(&mut self, _account: &str) -> bool { false }
    fn balance(&self, _account: &str) -> Option<i64> { None }
    fn deposit(&mut self, _account: &str, _cents: i64) -> Result<i64, BankError> {
        Err(BankError::AccountNotFound)
    }
    fn withdraw(&mut self, _account: &str, _cents: i64) -> Result<i64, BankError> {
        Err(BankError::AccountNotFound)
    }
    fn transfer(&mut self, _from: &str, _to: &str, _cents: i64) -> Result<(), BankError> {
        Err(BankError::AccountNotFound)
    }
    fn history(&self) -> &[String] { &self.log }
}

fn main() {
    let mut b = Bank::new();
    b.open("Ana");
    println!("{:?}", b.balance("Ana"));
}
