use std::num::ParseIntError;

fn somar_linhas(texto: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for linha in texto.lines() {
        if linha.is_empty() {
            continue;
        }
        let linha = linha.trim();
        let n: i64 = linha.parse()?;
        total += n;
    }
    Ok(total)
}

fn main() {
    println!("{:?}", somar_linhas("10\n20\n\n-5\n"));
    println!("{:?}", somar_linhas("10\nvinte\n30"));
}
