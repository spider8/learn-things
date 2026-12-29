use std::num::ParseIntError;

fn total(price: &str, quantity: &str) -> Result<f64, ParseIntError> {
    let price = price.trim().parse::<f64>().unwrap_or(0.0);
    let quantity = quantity.trim().parse::<u32>()?;
    Ok(price * f64::from(quantity))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
