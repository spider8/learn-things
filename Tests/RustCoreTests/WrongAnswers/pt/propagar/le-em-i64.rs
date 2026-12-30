fn somar(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    let x = a.parse::<i64>()?;
    let y = b.parse::<i64>()?;
    Ok(x + y)
}

fn main() {
    println!("{:?}", somar("20", "22"));
}
