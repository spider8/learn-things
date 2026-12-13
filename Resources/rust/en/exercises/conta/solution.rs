struct Account {
    holder: String,
    balance: i64,
}

impl Account {
    fn new(holder: &str) -> Self {
        Account { holder: holder.to_string(), balance: 0 }
    }

    fn deposit(&mut self, cents: i64) {
        if cents > 0 {
            self.balance += cents;
        }
    }

    fn withdraw(&mut self, cents: i64) -> bool {
        if cents <= 0 || cents > self.balance {
            return false;
        }
        self.balance -= cents;
        true
    }

    fn statement(&self) -> String {
        format!("{}: ${}.{:02}", self.holder, self.balance / 100, self.balance % 100)
    }
}

fn main() {
    let mut account = Account::new("Ana");
    account.deposit(10_000);
    let ok = account.withdraw(2_550);
    println!("{} (withdrawal: {ok})", account.statement());
}
