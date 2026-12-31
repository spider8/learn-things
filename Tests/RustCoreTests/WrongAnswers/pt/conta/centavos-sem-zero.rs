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

    fn withdraw(&mut self, cents: i64) -> bool {
        if cents >= self.balance {
            return false;
        }
        self.balance -= cents;
        true
    }

    fn statement(&self) -> String {
        format!("{}: R$ {},{}", self.holder, self.balance / 100, self.balance % 100)
    }
}

fn main() {}
