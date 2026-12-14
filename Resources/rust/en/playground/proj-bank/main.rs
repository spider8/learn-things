use std::io::{self, BufRead};
use playground::{Bank, format_dollars};

fn main() {
    let mut bank = Bank::new();
    for line in io::stdin().lock().lines().map_while(Result::ok) {
        let parts: Vec<&str> = line.split_whitespace().collect();
        match parts.as_slice() {
            ["open", name] => println!("open {name}: {}", bank.open(name)),
            ["deposit", name, v] => {
                let c: i64 = v.parse().unwrap_or(0);
                println!("deposit {name}: {:?}", bank.deposit(name, c));
            }
            ["transfer", from, to, v] => {
                let c: i64 = v.parse().unwrap_or(0);
                println!("transfer {from}->{to}: {:?}", bank.transfer(from, to, c));
            }
            _ => {}
        }
    }
    println!("--- Balances ---");
    for (name, cents) in bank.balances() {
        println!("{name:<10} {}", format_dollars(cents));
    }
    println!("--- Ledger ({} ops) ---", bank.history().len());
    for item in bank.history() {
        println!("  {item}");
    }
}
