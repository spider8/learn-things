use std::io::{self, BufRead};

fn avaliar(linha: &str) -> Result<f64, String> {
    let partes: Vec<&str> = linha.split_whitespace().collect();
    if partes.len() != 3 {
        return Err("use: <numero> <op> <numero>".into());
    }
    let a: f64 = partes[0].parse().map_err(|_| format!("número inválido: {}", partes[0]))?;
    let b: f64 = partes[2].parse().map_err(|_| format!("número inválido: {}", partes[2]))?;
    match partes[1] {
        "+" => Ok(a + b),
        "-" => Ok(a - b),
        "*" => Ok(a * b),
        "/" if b == 0.0 => Err("divisão por zero".into()),
        "/" => Ok(a / b),
        op => Err(format!("operador desconhecido: {op}")),
    }
}

fn main() {
    for linha in io::stdin().lock().lines().map_while(Result::ok) {
        let limpa = linha.trim();
        if limpa.is_empty() { continue; }
        match avaliar(limpa) {
            Ok(r) => println!("{limpa} = {r}"),
            Err(e) => println!("{limpa} -> erro: {e}"),
        }
    }
}
