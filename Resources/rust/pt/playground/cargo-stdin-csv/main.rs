mod parser;

use std::collections::BTreeMap;
use std::io::{self, BufRead};

fn main() {
    let mut totals: BTreeMap<String, i64> = BTreeMap::new();
    for (i, line) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
        if line.trim().is_empty() { continue; }
        match parser::parse_line(&line) {
            Ok((name, value)) => *totals.entry(name.to_string()).or_insert(0) += i64::from(value),
            Err(msg) => eprintln!("linha {} ignorada: {msg}", i + 1),
        }
    }
    for (name, total) in totals {
        println!("{name}: {total}");
    }
}
