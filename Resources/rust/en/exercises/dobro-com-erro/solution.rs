use std::num::ParseIntError;

fn double(text: &str) -> Result<i32, ParseIntError> {
    let n: i32 = text.trim().parse()?;
    Ok(n * 2)
}

fn main() {
    match double("21") {
        Ok(n) => println!("{n}"),
        Err(e) => println!("error: {e}"),
    }
}
