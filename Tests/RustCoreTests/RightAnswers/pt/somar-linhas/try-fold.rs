fn somar_linhas(texto: &str) -> Result<i64, std::num::ParseIntError> {
    texto.lines().map(str::trim).filter(|l| !l.is_empty()).try_fold(0, |total, l| Ok(total + l.parse::<i64>()?))
}

fn main() {}
