fn somar(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    let x = a.parse::<i32>()?;
    let y = b.parse::<i32>()?;
    Ok(i64::from(x) + i64::from(y))
}

fn main() {
    println!("{:?}", somar("20", "22"));
}
