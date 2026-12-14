use std::collections::BTreeMap;

#[derive(Debug, PartialEq, Eq)]
pub enum BankError { InvalidAmount, AccountNotFound, InsufficientFunds, SameAccount }

pub struct Bank {
    accounts: BTreeMap<String, i64>,
    log: Vec<String>,
}

pub fn format_dollars(cents: i64) -> String {
    format!("${}.{:02}", cents / 100, (cents % 100).abs())
}

impl Default for Bank {
    fn default() -> Self { Self::new() }
}

impl Bank {
    pub fn new() -> Self { Self { accounts: BTreeMap::new(), log: Vec::new() } }

    pub fn open(&mut self, name: &str) -> bool {
        let n = name.trim();
        if n.is_empty() || self.accounts.contains_key(n) { return false; }
        self.accounts.insert(n.to_string(), 0);
        true
    }

    pub fn deposit(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
        if cents <= 0 { return Err(BankError::InvalidAmount); }
        let s = self.accounts.get_mut(account).ok_or(BankError::AccountNotFound)?;
        *s += cents;
        let next = *s;
        self.log.push(format!("+{} into {account}", format_dollars(cents)));
        Ok(next)
    }

    pub fn transfer(&mut self, from: &str, to: &str, cents: i64) -> Result<(), BankError> {
        if cents <= 0 { return Err(BankError::InvalidAmount); }
        if from == to { return Err(BankError::SameAccount); }
        let source = self.accounts.get(from).copied().ok_or(BankError::AccountNotFound)?;
        if !self.accounts.contains_key(to) { return Err(BankError::AccountNotFound); }
        if source < cents { return Err(BankError::InsufficientFunds); }
        *self.accounts.get_mut(from).unwrap() -= cents;
        *self.accounts.get_mut(to).unwrap() += cents;
        self.log.push(format!("{from} -> {to}: {}", format_dollars(cents)));
        Ok(())
    }

    pub fn balances(&self) -> Vec<(&str, i64)> {
        self.accounts.iter().map(|(k, &v)| (k.as_str(), v)).collect()
    }

    pub fn history(&self) -> &[String] { &self.log }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn atomic_transfer() {
        let mut b = Bank::new();
        b.open("Ana");
        b.open("Bea");
        b.deposit("Ana", 10_000).unwrap();
        assert_eq!(b.transfer("Ana", "Ghost", 500), Err(BankError::AccountNotFound));
        assert_eq!(b.transfer("Ana", "Bea", 3_500), Ok(()));
        assert_eq!(b.balances(), vec![("Ana", 6_500), ("Bea", 3_500)]);
    }
}
