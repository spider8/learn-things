use std::num::ParseIntError;

// Ignora o que não é número em vez de devolver o erro.
fn somar_linhas(texto: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for linha in texto.lines() {
        if let Ok(n) = linha.trim().parse::<i64>() {
            total += n;
        }
    }
    Ok(total)
}

fn main() {}
