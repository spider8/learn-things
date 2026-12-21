// Soma em i32 e só depois amplia: o limite estoura.
fn somar(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    let x = a.parse::<i32>()?;
    let y = b.parse::<i32>()?;
    Ok(i64::from(x + y))
}

fn main() {}
