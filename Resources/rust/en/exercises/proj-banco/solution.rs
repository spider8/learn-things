use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
enum BankError {
    InvalidAmount,
    AccountNotFound,
    InsufficientFunds,
    SameAccount,
}

struct Bank {
    accounts: HashMap<String, i64>,
    log: Vec<String>,
}

impl Bank {
    fn new() -> Self {
        Self { accounts: HashMap::new(), log: Vec::new() }
    }

    fn open(&mut self, account: &str) -> bool {
        let nome = account.trim();
        if nome.is_empty() || self.accounts.contains_key(nome) {
            return false;
        }
        self.accounts.insert(nome.to_string(), 0);
        true
    }

    fn balance(&self, account: &str) -> Option<i64> {
        self.accounts.get(account).copied()
    }

    fn deposit(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
        if cents <= 0 { return Err(BankError::InvalidAmount); }
        let s = self.accounts.get_mut(account).ok_or(BankError::AccountNotFound)?;
        *s += cents;
        let novo = *s;
        self.log.push(format!("+{cents} {account}"));
        Ok(novo)
    }

    fn withdraw(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
        if cents <= 0 { return Err(BankError::InvalidAmount); }
        let s = self.accounts.get_mut(account).ok_or(BankError::AccountNotFound)?;
        if *s < cents { return Err(BankError::InsufficientFunds); }
        *s -= cents;
        let novo = *s;
        self.log.push(format!("-{cents} {account}"));
        Ok(novo)
    }

    fn transfer(&mut self, from: &str, to: &str, cents: i64) -> Result<(), BankError> {
        if cents <= 0 { return Err(BankError::InvalidAmount); }
        if from == to { return Err(BankError::SameAccount); }
        let saldo_origem = self.accounts.get(from).copied().ok_or(BankError::AccountNotFound)?;
        if !self.accounts.contains_key(to) {
            return Err(BankError::AccountNotFound);
        }
        if saldo_origem < cents {
            return Err(BankError::InsufficientFunds);
        }
        *self.accounts.get_mut(from).unwrap() -= cents;
        *self.accounts.get_mut(to).unwrap() += cents;
        self.log.push(format!("{from}->{to} {cents}"));
        Ok(())
    }

    fn history(&self) -> &[String] { &self.log }
}

fn main() {
    let mut b = Bank::new();
    b.open("Ana");
    let _ = b.deposit("Ana", 500);
    println!("{:?}", b.balance("Ana"));
}
