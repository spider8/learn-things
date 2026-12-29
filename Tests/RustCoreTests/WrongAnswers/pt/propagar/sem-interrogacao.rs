// Dá a soma certa, mas sem o `?`, que é o que se pratica aqui.
fn somar(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    a.parse::<i32>().and_then(|x| b.parse::<i32>().map(|y| i64::from(x) + i64::from(y)))
}

fn main() {}
