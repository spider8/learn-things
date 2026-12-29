fn total(price: &str, quantity: &str) -> Result<f64, String> {
    let price: f64 = price.trim().parse().map_err(|e| format!("price: {e}"))?;
    let quantity: u32 = quantity.trim().parse().map_err(|e| format!("quantity: {e}"))?;
    Ok(price * f64::from(quantity))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
