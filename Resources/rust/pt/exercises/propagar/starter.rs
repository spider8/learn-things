fn somar(a: &str, b: &str) -> Result<i64, std::num::ParseIntError> {
    let x = match a.parse::<i32>() { Ok(n) => n, Err(e) => return Err(e) };
    let y = match b.parse::<i32>() { Ok(n) => n, Err(e) => return Err(e) };
    Ok(x as i64 + y as i64)
}

fn main() {
    println!("{:?}", somar("20", "22"));
}
