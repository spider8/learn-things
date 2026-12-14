use std::io::{self, BufRead};

fn main() {
    for line in io::stdin().lock().lines().map_while(Result::ok) {
        let expr = line.trim();
        if expr.is_empty() { continue; }
        match playground::evaluate(expr) {
            Ok(v) => println!("{expr} = {v}"),
            Err(e) => println!("{expr} -> error: {e:?}"),
        }
    }
}
