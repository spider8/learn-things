use std::num::ParseIntError;

// Faça compilar: dobro usa ? mas promete devolver um i32.

fn double(text: &str) -> i32 {
    let n: i32 = text.trim().parse()?;
    n * 2
}

fn main() {
    match double("21") {
        Ok(n) => println!("{n}"),
        Err(e) => println!("erro: {e}"),
    }
}
