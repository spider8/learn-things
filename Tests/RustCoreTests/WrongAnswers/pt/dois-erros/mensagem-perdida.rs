use std::error::Error;

fn total(price: &str, quantity: &str) -> Result<f64, Box<dyn Error>> {
    let price = price.trim().parse::<f64>().map_err(|_| "preço inválido")?;
    let quantity = quantity.trim().parse::<u32>()?;
    Ok(price * f64::from(quantity))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
