// Adds in i32 and only then widens: the limit overflows.
fn add(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    let x = a.parse::<i32>()?;
    let y = b.parse::<i32>()?;
    Ok(i64::from(x + y))
}

fn main() {}
