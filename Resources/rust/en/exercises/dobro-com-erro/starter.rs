use std::num::ParseIntError;

// Make it compile: double uses ? but promises to return an i32.

fn double(text: &str) -> i32 {
    let n: i32 = text.trim().parse()?;
    n * 2
}

fn main() {
    match double("21") {
        Ok(n) => println!("{n}"),
        Err(e) => println!("error: {e}"),
    }
}
