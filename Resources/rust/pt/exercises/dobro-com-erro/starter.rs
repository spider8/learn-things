use std::num::ParseIntError;

// Faça compilar: dobro usa ? mas promete devolver um i32.

fn dobro(texto: &str) -> i32 {
    let n: i32 = texto.trim().parse()?;
    n * 2
}

fn main() {
    match dobro("21") {
        Ok(n) => println!("{n}"),
        Err(e) => println!("erro: {e}"),
    }
}
