use std::num::ParseIntError;

// Mude o tipo de erro do retorno: os dois `?` precisam caber nele.

fn total(preco: &str, quantidade: &str) -> Result<f64, ParseIntError> {
    let preco = preco.trim().parse::<f64>()?;
    let quantidade = quantidade.trim().parse::<u32>()?;
    Ok(preco * f64::from(quantidade))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
