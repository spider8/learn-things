use std::num::ParseIntError;

fn dobro(texto: &str) -> Result<i32, ParseIntError> {
    let n: i32 = texto.trim().parse()?;
    Ok(n * 2)
}

fn main() {
    match dobro("21") {
        Ok(n) => println!("{n}"),
        Err(e) => println!("erro: {e}"),
    }
}
