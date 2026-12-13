struct Account {
    holder: String,
    balance: i64,
}

impl Account {
    fn new(holder: &str) -> Self {
        Account { holder: holder.to_string(), balance: 0 }
    }

    fn deposit(&mut self, cents: i64) {
        self.balance += cents;
    }

    // Subtracts before checking.
    fn withdraw(&mut self, cents: i64) -> bool {
        self.balance -= cents;
        self.balance >= 0
    }

    fn statement(&self) -> String {
        format!("{}: ${}.{:02}", self.holder, self.balance / 100, self.balance % 100)
    }
}

fn main() {}
