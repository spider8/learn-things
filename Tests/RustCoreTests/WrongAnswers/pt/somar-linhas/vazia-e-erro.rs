use std::num::ParseIntError;

// Não pula as linhas vazias: o parse de "" falha.
fn somar_linhas(texto: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for linha in texto.lines() {
        let n: i64 = linha.trim().parse()?;
        total += n;
    }
    Ok(total)
}

fn main() {}
