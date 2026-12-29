use std::error::Error;

fn total(preco: &str, quantidade: &str) -> Result<f64, Box<dyn Error>> {
    let preco = preco.trim().parse::<f64>().map_err(|_| "preço inválido")?;
    let quantidade = quantidade.trim().parse::<u32>()?;
    Ok(preco * f64::from(quantidade))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
