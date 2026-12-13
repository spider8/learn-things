use std::num::ParseIntError;

fn somar_linhas(texto: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for linha in texto.lines() {
        let linha = linha.trim();
        if linha.is_empty() {
            continue;
        }
        let n: i32 = linha.parse()?;
        total += n as i64;
    }
    Ok(total)
}

fn main() {}
