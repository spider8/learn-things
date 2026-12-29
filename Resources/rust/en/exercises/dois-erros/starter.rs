use std::num::ParseIntError;

// Change the error type of the return: both `?` have to fit in it.

fn total(price: &str, quantity: &str) -> Result<f64, ParseIntError> {
    let price = price.trim().parse::<f64>()?;
    let quantity = quantity.trim().parse::<u32>()?;
    Ok(price * f64::from(quantity))
}

fn main() {
    println!("{:?}", total("2.5", "4"));
}
