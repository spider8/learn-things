// Implemente a conta. Os valores são em centavos.

struct Account {
    holder: String,
    balance: i64,
}

impl Account {
    fn new(holder: &str) -> Self {
        Account { holder: String::new(), balance: -1 }
    }

    fn deposit(&mut self, cents: i64) {
    }

    fn withdraw(&mut self, cents: i64) -> bool {
        false
    }

    fn statement(&self) -> String {
        String::new()
    }
}

fn main() {
    let mut account = Account::new("Ana");
    account.deposit(10_000);
    let ok = account.withdraw(2_550);
    println!("{} (saque: {ok})", account.statement());
}
