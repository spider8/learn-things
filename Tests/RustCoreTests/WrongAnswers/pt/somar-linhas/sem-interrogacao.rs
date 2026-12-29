// O enunciado pede o `?`.
fn somar_linhas(texto: &str) -> Result<i64, std::num::ParseIntError> {
    let mut total = 0;
    for linha in texto.lines().map(str::trim).filter(|l| !l.is_empty()) {
        match linha.parse::<i64>() {
            Ok(n) => total += n,
            Err(e) => return Err(e),
        }
    }
    Ok(total)
}

fn main() {}
