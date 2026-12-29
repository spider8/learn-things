fn total(preco: &str, quantidade: &str) -> Result<f64, String> {
    let preco: f64 = preco.trim().parse().map_err(|e| format!("preço: {e}"))?;
    let quantidade: u32 = quantidade.trim().parse().map_err(|e| format!("quantidade: {e}"))?;
    Ok(preco * f64::from(quantidade))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
