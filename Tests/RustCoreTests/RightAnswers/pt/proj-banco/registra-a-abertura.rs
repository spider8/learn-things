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
        Self {
            accounts: HashMap::new(),
            log: Vec::new(),
        }
    }

    fn open(&mut self, account: &str) -> bool {
        if account.trim().is_empty() || self.accounts.contains_key(account) {
            return false;
        }
        self.accounts.insert(account.to_string(), 0);
        self.log.push(format!("abriu {account}"));
        true
    }

    fn balance(&self, account: &str) -> Option<i64> {
        self.accounts.get(account).copied()
    }

    fn deposit(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
        if cents <= 0 {
            return Err(BankError::InvalidAmount);
        }
        let s = self
            .accounts
            .get_mut(account)
            .ok_or(BankError::AccountNotFound)?;
        *s = s.checked_add(cents).ok_or(BankError::Overflow)?;
        let new_balance = *s;
        self.log.push(format!("+{cents} {account}"));
        Ok(new_balance)
    }

    fn withdraw(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
        if cents <= 0 {
            return Err(BankError::InvalidAmount);
        }
        let s = self
            .accounts
            .get_mut(account)
            .ok_or(BankError::AccountNotFound)?;
        if *s < cents {
            return Err(BankError::InsufficientFunds);
        }
        *s -= cents;
        let new_balance = *s;
        self.log.push(format!("-{cents} {account}"));
        Ok(new_balance)
    }

    fn transfer(&mut self, from: &str, to: &str, cents: i64) -> Result<(), BankError> {
        if cents <= 0 {
            return Err(BankError::InvalidAmount);
        }
        if from == to {
            return Err(BankError::SameAccount);
        }
        let from_balance = self
            .accounts
            .get(from)
            .copied()
            .ok_or(BankError::AccountNotFound)?;
        let to_balance = self
            .accounts
            .get(to)
            .copied()
            .ok_or(BankError::AccountNotFound)?;
        if from_balance < cents {
            return Err(BankError::InsufficientFunds);
        }
        let new_to = to_balance.checked_add(cents).ok_or(BankError::Overflow)?;
        self.accounts.insert(from.to_string(), from_balance - cents);
        self.accounts.insert(to.to_string(), new_to);
        self.log.push(format!("{from}->{to} {cents}"));
        Ok(())
    }

    fn history(&self) -> &[String] {
        &self.log
    }
}

fn main() {
    let mut b = Bank::new();
    b.open("Ana");
    let _ = b.deposit("Ana", 500);
    println!("{:?}", b.balance("Ana"));
}
