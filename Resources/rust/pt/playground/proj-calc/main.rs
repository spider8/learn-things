use std::io::{self, BufRead};

fn main() {
    for linha in io::stdin().lock().lines().map_while(Result::ok) {
        let expr = linha.trim();
        if expr.is_empty() { continue; }
        match playground::avaliar(expr) {
            Ok(v) => println!("{expr} = {v}"),
            Err(e) => println!("{expr} -> erro: {e:?}"),
        }
    }
}
