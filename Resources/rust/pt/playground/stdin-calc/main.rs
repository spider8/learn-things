use std::io::{self, BufRead};

fn evaluate(line: &str) -> Result<f64, String> {
    let parts: Vec<&str> = line.split_whitespace().collect();
    if parts.len() != 3 {
        return Err("use: <numero> <op> <numero>".into());
    }
    let a: f64 = parts[0].parse().map_err(|_| format!("número inválido: {}", parts[0]))?;
    let b: f64 = parts[2].parse().map_err(|_| format!("número inválido: {}", parts[2]))?;
    match parts[1] {
        "+" => Ok(a + b),
        "-" => Ok(a - b),
        "*" => Ok(a * b),
        "/" if b == 0.0 => Err("divisão por zero".into()),
        "/" => Ok(a / b),
        op => Err(format!("operador desconhecido: {op}")),
    }
}

fn main() {
    for line in io::stdin().lock().lines().map_while(Result::ok) {
        let clean = line.trim();
        if clean.is_empty() { continue; }
        match evaluate(clean) {
            Ok(r) => println!("{clean} = {r}"),
            Err(e) => println!("{clean} -> erro: {e}"),
        }
    }
}
