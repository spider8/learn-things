use std::collections::HashMap;
#[derive(Debug, PartialEq, Eq)]
enum BankError { InvalidAmount, AccountNotFound, InsufficientFunds, SameAccount, Overflow }
struct Bank { accounts: HashMap<String, i64>, log: Vec<String> }
impl Bank {
    fn new() -> Self { Self { accounts: HashMap::new(), log: Vec::new() } }
    fn open(&mut self, c: &str) -> bool { if c.trim().is_empty() || self.accounts.contains_key(c) { return false; } self.accounts.insert(c.into(), 0); true }
    fn balance(&self, c: &str) -> Option<i64> { self.accounts.get(c).copied() }
    fn deposit(&mut self, c: &str, v: i64) -> Result<i64, BankError> { if v <= 0 { return Err(BankError::InvalidAmount); } let s = self.accounts.get_mut(c).ok_or(BankError::AccountNotFound)?; *s += v; self.log.push("d".into()); Ok(*s) }
    fn withdraw(&mut self, c: &str, v: i64) -> Result<i64, BankError> { if v <= 0 { return Err(BankError::InvalidAmount); } let s = self.accounts.get_mut(c).ok_or(BankError::AccountNotFound)?; if *s < v { return Err(BankError::InsufficientFunds); } *s -= v; self.log.push("s".into()); Ok(*s) }
    fn transfer(&mut self, from: &str, to: &str, v: i64) -> Result<(), BankError> {
        self.withdraw(from, v)?;
        self.deposit(to, v)?;
        Ok(())
    }
    fn history(&self) -> &[String] { &self.log }
}
